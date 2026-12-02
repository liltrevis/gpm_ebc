import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/constants.dart';
import '../core/format.dart';
import '../models/document_dossier.dart';
import '../models/dossier_suivi.dart';
import '../models/personnel.dart';

/// Production des documents individuels (Word .docx) a partir du dossier
/// de suivi. La mise en page reprend celle des PDF produits par
/// [DossierPdfService].
class DossierWordService {
  static const String _unite = AppUnit.libelle;

  /// Largeur utile de la page A4 portrait (twips), marges de 720 comprises.
  static const int _largeurPage = 10400;

  static Uint8List? _logo;
  static bool _logoTente = false;

  static Future<Uint8List?> _logoBytes() async {
    if (_logoTente) return _logo;
    _logoTente = true;
    try {
      final data = await rootBundle.load(AppImages.logo);
      _logo = data.buffer.asUint8List();
    } catch (_) {
      _logo = null;
    }
    return _logo;
  }

  static String _titreDocument(DocumentDossier type) {
    switch (type) {
      case DocumentDossier.ficheSuivi:
        return 'FICHE DE SUIVI DU PERSONNEL';
      case DocumentDossier.rapportMhs:
        return 'RAPPORT SUR LA MANIÈRE HABITUELLE DE SERVIR';
      case DocumentDossier.ficheNotation:
        return 'FICHE DE NOTATION MENSUELLE';
      case DocumentDossier.historiqueMedical:
        return 'HISTORIQUE MÉDICAL';
      case DocumentDossier.relevePunitions:
        return 'RELEVÉ DES PUNITIONS';
      case DocumentDossier.parcoursQualifications:
        return 'PARCOURS ET QUALIFICATIONS';
      case DocumentDossier.ficheIndividuelle:
        return 'FICHE INDIVIDUELLE DE RENSEIGNEMENTS';
    }
  }

  static String _baseFichier(DocumentDossier type) {
    switch (type) {
      case DocumentDossier.ficheSuivi:
        return 'fiche_suivi';
      case DocumentDossier.rapportMhs:
        return 'rapport_mhs';
      case DocumentDossier.ficheNotation:
        return 'fiche_notation';
      case DocumentDossier.historiqueMedical:
        return 'historique_medical';
      case DocumentDossier.relevePunitions:
        return 'releve_punitions';
      case DocumentDossier.parcoursQualifications:
        return 'parcours_qualifications';
      case DocumentDossier.ficheIndividuelle:
        return 'fiche_individuelle';
    }
  }

  /// Nom de fichier propose a l'export.
  static String nomFichier(DocumentDossier type, Personnel p) {
    final identifiant = (p.matricule ?? '').trim().isNotEmpty
        ? p.matricule!.trim()
        : (p.id?.toString() ?? 'individu');
    return '${_slug('${_baseFichier(type)}_$identifiant')}_${aujourdHui()}.docx';
  }

  /// Construit le document Word demande.
  static Future<Uint8List> construire({
    required DocumentDossier type,
    required Personnel personnel,
    List<DossierParcours> parcours = const [],
    List<DossierPunition> punitions = const [],
    List<DossierMedical> medical = const [],
    List<DossierNotation> notations = const [],
    List<EvenementDossier> historique = const [],
    bool inclureMedical = false,
  }) async {
    final logo = await _logoBytes();
    final corps = StringBuffer();
    if (logo != null && logo.isNotEmpty) corps.write(_logoXml);
    corps.write(_entete(type, personnel));
    switch (type) {
      case DocumentDossier.ficheSuivi:
        _ficheSuivi(corps, personnel, parcours, punitions, medical, notations,
            historique, inclureMedical);
      case DocumentDossier.rapportMhs:
        _rapportMhs(corps, personnel, notations);
      case DocumentDossier.ficheNotation:
        _ficheNotation(corps, personnel, notations);
      case DocumentDossier.historiqueMedical:
        _historiqueMedical(corps, personnel, medical, inclureMedical);
      case DocumentDossier.relevePunitions:
        _relevePunitions(corps, personnel, punitions);
      case DocumentDossier.parcoursQualifications:
        _parcoursQualifications(corps, personnel, parcours);
      case DocumentDossier.ficheIndividuelle:
        _ficheIndividuelle(corps, personnel);
    }
    corps.write(_piedDePage());
    return _packager(_document(corps.toString()), logo);
  }

  // ---------------------------------------------------------------------------
  // Contenu par type de document
  // ---------------------------------------------------------------------------
  static void _ficheSuivi(
    StringBuffer b,
    Personnel p,
    List<DossierParcours> parcours,
    List<DossierPunition> punitions,
    List<DossierMedical> medical,
    List<DossierNotation> notations,
    List<EvenementDossier> historique,
    bool inclureMedical,
  ) {
    b.write(_titreSection('Identification'));
    b.write(_identite(p));

    b.write(_titreSection('Parcours, missions et qualifications'));
    if (parcours.isEmpty) {
      b.write(_aucune('Aucune mission, stage ou qualification enregistrée.'));
    } else {
      b.write(_tableau(
        const ['Date', 'Type', 'Libellé', 'Certificat', 'Lieu'],
        [
          for (final e in parcours)
            [
              formatDateFr(e.date),
              kTypesParcours[e.type] ?? '',
              _valeur(e.libelle),
              _valeur(e.certificat),
              _valeur(e.lieu),
            ],
        ],
        const [1100, 1200, 3400, 2400, 2300],
      ));
    }

    b.write(_titreSection('Punitions'));
    if (punitions.isEmpty) {
      b.write(_aucune('Aucune punition enregistrée.'));
    } else {
      b.write(_tableau(
        const ['Date', 'Motif', 'Sanction', 'Durée', 'Autorité'],
        [
          for (final e in punitions)
            [
              formatDateFr(e.date),
              _valeur(e.motif),
              _valeur(e.sanction),
              _valeur(e.duree),
              _valeur(e.autorite),
            ],
        ],
        const [1100, 2400, 2400, 1200, 3300],
      ));
    }

    if (inclureMedical) {
      b.write(_titreSection('Dossier médical'));
      if (medical.isEmpty) {
        b.write(_aucune('Aucune entrée médicale.'));
      } else {
        b.write(_tableau(
          const ['Date', 'Maladie', 'Traitement', 'Aptitude', 'Médecin'],
          [
            for (final e in medical)
              [
                formatDateFr(e.date),
                _valeur(e.maladie),
                _valeur(e.traitement),
                _valeur(e.aptitude),
                _valeur(e.medecin),
              ],
          ],
          const [1100, 2400, 2400, 1500, 3000],
        ));
      }
    }

    b.write(_titreSection('Manière habituelle de servir et notations'));
    final derniere = notations.isEmpty ? null : notations.first;
    if (derniere != null) {
      if (_nonVide(derniere.forces)) {
        b.write(_paragraphe('Forces', derniere.forces));
      }
      if (_nonVide(derniere.faiblesses)) {
        b.write(_paragraphe('Faiblesses', derniere.faiblesses));
      }
      if (_nonVide(derniere.appreciation)) {
        b.write(_paragraphe('Appréciation', derniere.appreciation));
      }
    }
    if (notations.isEmpty) {
      b.write(_aucune('Aucune notation mensuelle.'));
    } else {
      b.write(_tableau(
        const ['Période', 'Note', 'Appréciation', 'Évaluateur'],
        [
          for (final e in notations)
            [
              libellePeriode(e.periode),
              noteSur20(e.note),
              _valeur(e.appreciation),
              _valeur(e.evaluateur),
            ],
        ],
        const [1500, 1000, 5100, 2800],
      ));
    }

    b.write(_titreSection('Historique personnel'));
    if (historique.isEmpty) {
      b.write(_aucune('Aucun événement enregistré.'));
    } else {
      b.write(_tableau(
        const ['Date', 'Catégorie', 'Événement', 'Détail'],
        [
          for (final e in historique)
            [
              formatDateFr(e.date),
              kCategoriesEvenement[e.categorie] ?? '',
              e.titre,
              _valeur(e.detail),
            ],
        ],
        const [1100, 1500, 4000, 3800],
      ));
    }

    b.write(_signature());
  }

  static void _rapportMhs(
    StringBuffer b,
    Personnel p,
    List<DossierNotation> notations,
  ) {
    final derniere = notations.isEmpty ? null : notations.first;
    b.write(_titreSection('Identification'));
    b.write(_identite(p));
    b.write(_titreSection('Manière habituelle de servir'));
    if (derniere == null) {
      b.write(_aucune('Aucune appréciation enregistrée.'));
    } else {
      b.write(_paragraphe('Forces', derniere.forces));
      b.write(_paragraphe('Faiblesses', derniere.faiblesses));
      b.write(_paragraphe('Appréciation générale', derniere.appreciation));
    }
    b.write(_titreSection('Appréciations mensuelles'));
    if (notations.isEmpty) {
      b.write(_aucune('Aucune notation mensuelle.'));
    } else {
      b.write(_tableau(
        const ['Période', 'Note', 'Appréciation', 'Évaluateur'],
        [
          for (final e in notations)
            [
              libellePeriode(e.periode),
              noteSur20(e.note),
              _valeur(e.appreciation),
              _valeur(e.evaluateur),
            ],
        ],
        const [1500, 1000, 5100, 2800],
      ));
    }
    b.write(_signature());
  }

  static void _ficheNotation(
    StringBuffer b,
    Personnel p,
    List<DossierNotation> notations,
  ) {
    b.write(_titreSection('Identification'));
    b.write(_identite(p));
    b.write(_titreSection('Notations mensuelles'));
    if (notations.isEmpty) {
      b.write(_aucune('Aucune notation enregistrée.'));
    }
    for (final e in notations) {
      b.write(_p(
        '${libellePeriode(e.periode)} - ${noteSur20(e.note)}',
        bold: true,
        taille: 20,
      ));
      b.write(_p('Date : ${formatDateFr(e.date)}', taille: 18));
      b.write(_paragraphe('Forces', e.forces));
      b.write(_paragraphe('Faiblesses', e.faiblesses));
      b.write(_paragraphe('Appréciation', e.appreciation));
      b.write(_paragraphe('Évaluateur', e.evaluateur));
    }
    b.write(_signature());
  }

  static void _historiqueMedical(
    StringBuffer b,
    Personnel p,
    List<DossierMedical> medical,
    bool inclureMedical,
  ) {
    b.write(_titreSection('Identification'));
    b.write(_identite(p));
    b.write(_titreSection('Historique médical'));
    if (!inclureMedical) {
      b.write(_aucune('Accès au dossier médical non autorisé.'));
      return;
    }
    if (medical.isEmpty) {
      b.write(_aucune('Aucune entrée médicale enregistrée.'));
    } else {
      b.write(_tableau(
        const [
          'Date',
          'Maladie',
          'Traitement',
          'Aptitude',
          'Médecin',
          'Informations',
        ],
        [
          for (final e in medical)
            [
              formatDateFr(e.date),
              _valeur(e.maladie),
              _valeur(e.traitement),
              _valeur(e.aptitude),
              _valeur(e.medecin),
              _valeur(e.infos),
            ],
        ],
        const [1000, 2200, 2200, 1400, 1800, 1800],
      ));
    }
    b.write(_signature());
  }

  static void _relevePunitions(
    StringBuffer b,
    Personnel p,
    List<DossierPunition> punitions,
  ) {
    b.write(_titreSection('Identification'));
    b.write(_identite(p));
    b.write(_titreSection('Punitions et sanctions'));
    if (punitions.isEmpty) {
      b.write(_aucune('Aucune punition enregistrée.'));
    } else {
      b.write(_tableau(
        const [
          'Date',
          'Motif',
          'Sanction',
          'Durée',
          'Autorité',
          'Référence',
        ],
        [
          for (final e in punitions)
            [
              formatDateFr(e.date),
              _valeur(e.motif),
              _valeur(e.sanction),
              _valeur(e.duree),
              _valeur(e.autorite),
              _valeur(e.reference),
            ],
        ],
        const [1000, 2200, 2200, 900, 2000, 2100],
      ));
      for (final e in punitions) {
        if (_nonVide(e.observation)) {
          b.write(_paragraphe('Observation', e.observation));
        }
      }
    }
    b.write(_signature());
  }

  static void _parcoursQualifications(
    StringBuffer b,
    Personnel p,
    List<DossierParcours> parcours,
  ) {
    final groupes = <TypeParcours, List<DossierParcours>>{};
    for (final e in parcours) {
      groupes.putIfAbsent(e.type, () => []).add(e);
    }
    b.write(_titreSection('Identification'));
    b.write(_identite(p));
    b.write(_titreSection('Parcours et qualifications'));
    if (parcours.isEmpty) {
      b.write(_aucune('Aucune mission, stage ou qualification enregistrée.'));
    }
    for (final type in TypeParcours.values) {
      final entrees = groupes[type];
      if (entrees == null || entrees.isEmpty) continue;
      b.write(_p(kTypesParcours[type] ?? '', bold: true, taille: 19));
      b.write(_tableau(
        const [
          'Date',
          'Libellé',
          'Certificat',
          'Lieu',
          'Durée',
          'Observation',
        ],
        [
          for (final e in entrees)
            [
              formatDateFr(e.date),
              _valeur(e.libelle),
              _valeur(e.certificat),
              _valeur(e.lieu),
              _valeur(e.duree),
              _valeur(e.observation),
            ],
        ],
        const [1000, 2600, 1800, 1500, 1000, 2500],
      ));
    }
    b.write(_signature());
  }

  static void _ficheIndividuelle(StringBuffer b, Personnel p) {
    b.write(_titreSection('Identification'));
    b.write(_identite(p));
    b.write(_titreSection('Données administratives'));
    b.write(_tableau2([
      ['N° CIM', _valeur(p.numeroCim)],
      ['CNI', _valeur(p.cni)],
      ['NNI', _valeur(p.nni)],
      ['Passeport', _valeur(p.passeport)],
      ['MUGFCI', _valeur(p.mugfci)],
      ['FPM', _valeur(p.fpm)],
      ['CMU', _valeur(p.cmu)],
      ['Livret matricule', _valeur(p.livretMatricule)],
      ['Dossier pension', _valeur(p.dossierPension)],
      ['Taille (m)', p.taille?.toString() ?? '-'],
    ]));
    b.write(_titreSection('Famille et contact'));
    b.write(_tableau2([
      ['Situation matrimoniale', _valeur(p.situationMatrimonialeLibelle)],
      ['Conjoint', _valeur(p.nomConjoint)],
      ['Nombre d\'enfants', p.nombreEnfants?.toString() ?? '-'],
      ['Téléphone', _valeur(p.telephone)],
      ['Personne à appeler', _valeur(p.personneAppeler)],
      ['Habitation', _valeur(p.lieuHabitation)],
    ]));
    b.write(_titreSection('Formation et diplômes'));
    b.write(_tableau2([
      ['Diplôme militaire', _valeur(p.diplomeMilitaire)],
      ['Diplôme civil', _valeur(p.diplomeCivil)],
      ['Niveau d\'étude', _valeur(p.niveauEtude)],
      ['Promotion', _valeur(p.promotionClasse)],
    ]));
    b.write(_p('Document généré par GPM-2EBC.',
        taille: 15, italique: true, couleur: '666666'));
  }

  // ---------------------------------------------------------------------------
  // Mise en page commune
  // ---------------------------------------------------------------------------
  static String _entete(DocumentDossier type, Personnel p) {
    final identite = [
      (p.gradeLibelle ?? p.gradeCode ?? '').trim(),
      p.nomPrenoms.trim(),
    ].where((v) => v.isNotEmpty).join(' ');
    final b = StringBuffer();
    b.write(_p(_unite, bold: true, taille: 23, align: 'center'));
    b.write(_p(_titreDocument(type), bold: true, taille: 21, align: 'center'));
    if (identite.isNotEmpty) {
      b.write(_p(identite, taille: 20, align: 'center'));
    }
    b.write('<w:p><w:pPr>'
        '<w:pBdr><w:bottom w:val="single" w:sz="6" w:space="1" '
        'w:color="808080"/></w:pBdr>'
        '<w:spacing w:before="0" w:after="120"/>'
        '</w:pPr></w:p>');
    return b.toString();
  }

  static String _piedDePage() {
    return _p(
      'Généré le ${formatDateHeureFr(DateTime.now().toIso8601String())}'
      ' - GPM-2EBC',
      taille: 14,
      align: 'right',
      couleur: '666666',
    );
  }

  static String _titreSection(String titre) {
    return '<w:p><w:pPr>'
        '<w:pBdr><w:bottom w:val="single" w:sz="4" w:space="1" '
        'w:color="808080"/></w:pBdr>'
        '<w:spacing w:before="200" w:after="60"/>'
        '<w:rPr><w:b/><w:sz w:val="21"/><w:szCs w:val="21"/></w:rPr>'
        '</w:pPr><w:r><w:rPr><w:b/><w:sz w:val="21"/>'
        '<w:szCs w:val="21"/></w:rPr>'
        '<w:t xml:space="preserve">${_esc(titre)}</w:t></w:r></w:p>';
  }

  static String _aucune(String message) {
    return _p(message, taille: 16, italique: true, couleur: '666666');
  }

  static String _paragraphe(String libelle, String? valeur) {
    return _p(libelle, bold: true, taille: 18) +
        _p(_valeur(valeur), taille: 18);
  }

  static String _identite(Personnel p) {
    return _tableau2([
      ['Grade', _valeur(p.gradeLibelle ?? p.gradeCode)],
      ['Nom et prénoms', _valeur(p.nomPrenoms)],
      ['Matricule', _valeur(p.matricule)],
      ['Mécano', _valeur(p.mecano)],
      ['Catégorie', _valeur(p.categorieLibelle)],
      ['Genre', _valeur(p.genre)],
      ['Date de naissance', formatDateFr(p.dateNaissance)],
      ['Lieu de naissance', _valeur(p.lieuNaissance)],
      ['Peloton', _valeur(p.sectionLibelle)],
      ['Fonction', _valeur(p.fonctionLibelle)],
      ['Statut', _valeur(p.statutLibelle)],
      ['Date début service', formatDateFr(p.dateDebutService)],
      ['Unité de provenance', _valeur(p.uniteProvenance)],
      ['Date arrivée corps', formatDateFr(p.dateArriveeCorps)],
      ['Diplôme militaire', _valeur(p.diplomeMilitaire)],
      ['Diplôme civil', _valeur(p.diplomeCivil)],
      ['Niveau d\'étude', _valeur(p.niveauEtude)],
      ['Promotion', _valeur(p.promotionClasse)],
    ]);
  }

  static String _signature() {
    return _p('', taille: 12) +
        _p('Fait à ${AppUnit.localisation}, le ${formatDateFr(aujourdHui())}',
            taille: 18, align: 'right') +
        _p('Le Commandant d\'Escadron', bold: true, taille: 18, align: 'right') +
        _p('', taille: 18) +
        _p('______________________________', taille: 18, align: 'right');
  }

  // ---------------------------------------------------------------------------
  // Construction OOXML
  // ---------------------------------------------------------------------------
  static String _document(String corps) {
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document '
        'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" '
        'xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing" '
        'xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" '
        'xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">'
        '<w:body>$corps<w:sectPr>'
        '<w:pgSz w:w="11906" w:h="16838"/>'
        '<w:pgMar w:top="720" w:right="720" w:bottom="720" w:left="720" '
        'w:header="720" w:footer="720" w:gutter="0"/>'
        '</w:sectPr></w:body></w:document>';
  }

  static Uint8List _packager(String document, Uint8List? logo) {
    final avecLogo = logo != null && logo.isNotEmpty;
    final archive = Archive();
    void ajouter(String nom, List<int> contenu) =>
        archive.addFile(ArchiveFile(nom, contenu.length, contenu));

    ajouter('[Content_Types].xml', utf8.encode(_contentTypes));
    ajouter('_rels/.rels', utf8.encode(_rels));
    ajouter('word/document.xml', utf8.encode(document));
    if (avecLogo) {
      ajouter('word/_rels/document.xml.rels', utf8.encode(_documentRels));
      ajouter('word/media/image1.png', logo);
    }
    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }

  static String _tableau(
    List<String> entetes,
    List<List<String>> lignes,
    List<int> largeurs,
  ) {
    final b = StringBuffer();
    b.write('<w:tbl><w:tblPr><w:tblW w:w="$_largeurPage" w:type="dxa"/>'
        '<w:tblBorders>'
        '${_bord('top')}${_bord('left')}${_bord('bottom')}${_bord('right')}'
        '${_bord('insideH')}${_bord('insideV')}'
        '</w:tblBorders><w:tblLayout w:type="fixed"/></w:tblPr><w:tblGrid>');
    for (final largeur in largeurs) {
      b.write('<w:gridCol w:w="$largeur"/>');
    }
    b.write('</w:tblGrid>');
    if (entetes.isNotEmpty) {
      b.write(_tr([
        for (var i = 0; i < entetes.length; i++)
          _tc(entetes[i], largeur: largeurs[i], bold: true, fill: 'D9D9D9'),
      ]));
    }
    for (final ligne in lignes) {
      b.write(_tr([
        for (var i = 0; i < ligne.length; i++)
          _tc(ligne[i], largeur: largeurs[i]),
      ]));
    }
    b.write('</w:tbl>');
    return b.toString();
  }

  static String _tableau2(List<List<String>> lignes) {
    final b = StringBuffer();
    b.write('<w:tbl><w:tblPr><w:tblW w:w="$_largeurPage" w:type="dxa"/>'
        '<w:tblBorders>'
        '${_bord('top')}${_bord('left')}${_bord('bottom')}${_bord('right')}'
        '${_bord('insideH')}${_bord('insideV')}'
        '</w:tblBorders><w:tblLayout w:type="fixed"/></w:tblPr><w:tblGrid>'
        '<w:gridCol w:w="3000"/><w:gridCol w:w="7400"/>'
        '</w:tblGrid>');
    for (final ligne in lignes) {
      b.write(_tr([
        _tc(ligne[0], largeur: 3000, bold: true, fill: 'F2F2F2', taille: 18),
        _tc(ligne[1], largeur: 7400, taille: 18),
      ]));
    }
    b.write('</w:tbl>');
    return b.toString();
  }

  static String _bord(String cote) =>
      '<w:$cote w:val="single" w:sz="4" w:space="0" w:color="808080"/>';

  static String _tr(List<String> cellules) => '<w:tr>${cellules.join()}</w:tr>';

  static String _tc(
    String texte, {
    required int largeur,
    bool bold = false,
    String align = 'left',
    String? fill,
    int taille = 16,
  }) {
    final lignes = texte.split('\n');
    final paragraphes = StringBuffer();
    for (var i = 0; i < lignes.length; i++) {
      paragraphes.write(_p(
        lignes[i],
        bold: i == 0 && bold,
        taille: taille,
        align: align,
      ));
    }
    return '<w:tc><w:tcPr><w:tcW w:w="$largeur" w:type="dxa"/>'
        '${fill == null ? '' : '<w:shd w:val="clear" w:color="auto" w:fill="$fill"/>'}'
        '<w:vAlign w:val="center"/></w:tcPr>'
        '$paragraphes</w:tc>';
  }

  static String _p(
    String texte, {
    bool bold = false,
    bool italique = false,
    int taille = 20,
    String align = 'left',
    String? couleur,
  }) {
    final rpr = '<w:rPr>${bold ? '<w:b/>' : ''}${italique ? '<w:i/>' : ''}'
        '${couleur == null ? '' : '<w:color w:val="$couleur"/>'}'
        '<w:sz w:val="$taille"/><w:szCs w:val="$taille"/></w:rPr>';
    final contenu = texte
        .split('\n')
        .map((l) => '<w:t xml:space="preserve">${_esc(l)}</w:t>')
        .join('<w:br/>');
    return '<w:p><w:pPr><w:jc w:val="$align"/>'
        '<w:spacing w:after="40"/>$rpr</w:pPr>'
        '<w:r>$rpr$contenu</w:r></w:p>';
  }

  static String _esc(String texte) => texte
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');

  static bool _nonVide(String? valeur) =>
      valeur != null && valeur.trim().isNotEmpty;

  static String _valeur(String? valeur) {
    final v = (valeur ?? '').trim();
    return v.isEmpty ? '-' : v;
  }

  static String _slug(String texte) {
    final slug = texte
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return slug.isEmpty ? 'document' : slug;
  }

  static const String _logoXml = '''
<w:p><w:pPr><w:jc w:val="center"/></w:pPr><w:r><w:drawing>
<wp:inline distT="0" distB="0" distL="0" distR="0">
<wp:extent cx="400000" cy="400000"/><wp:docPr id="1" name="Logo escadron"/>
<a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture">
<pic:pic><pic:nvPicPr><pic:cNvPr id="1" name="image1.png"/><pic:cNvPicPr/></pic:nvPicPr>
<pic:blipFill><a:blip r:embed="rId1"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill>
<pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="400000" cy="400000"/></a:xfrm>
<a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic>
</a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>''';

  static const String _contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Default Extension="png" ContentType="image/png"/>'
      '<Override PartName="/word/document.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '</Types>';

  static const String _rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="word/document.xml"/></Relationships>';

  static const String _documentRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" '
      'Target="media/image1.png"/></Relationships>';
}
