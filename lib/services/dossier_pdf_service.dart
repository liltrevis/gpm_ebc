import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/constants.dart';
import '../core/format.dart';
import '../models/document_dossier.dart';
import '../models/dossier_suivi.dart';
import '../models/personnel.dart';

/// Production des documents individuels (PDF) a partir du dossier de suivi.
///
/// Les modeles officiels n'etant pas encore fournis, une mise en page
/// standard est utilisee. Elle pourra etre remplacee par les modeles
/// reglementaires sans changer l'interface de production.
class DossierPdfService {
  static const String _unite = AppUnit.libelle;

  static pw.Font? _regular;
  static pw.Font? _bold;
  static pw.MemoryImage? _logo;
  static bool _prepare = false;

  static Future<void> _preparer() async {
    if (_prepare) return;
    _prepare = true;
    try {
      final regular =
          await rootBundle.load('assets/fonts/Roboto-Regular.ttf');
      final bold = await rootBundle.load('assets/fonts/Roboto-Bold.ttf');
      _regular = pw.Font.ttf(regular);
      _bold = pw.Font.ttf(bold);
    } catch (_) {
      _regular = null;
      _bold = null;
    }
    try {
      final data = await rootBundle.load(AppImages.logo);
      _logo = pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      _logo = null;
    }
  }

  static pw.ThemeData? get _theme => _regular == null
      ? null
      : pw.ThemeData.withFont(base: _regular, bold: _bold);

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
    return '${_slug('${_baseFichier(type)}_$identifiant')}_${aujourdHui()}.pdf';
  }

  /// Construit le PDF du document demande.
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
    await _preparer();
    final doc = pw.Document(
      title: _titreDocument(type),
      author: _unite,
      creator: 'GPM-2EBC',
      theme: _theme,
    );
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(30, 42, 30, 34),
      theme: _theme,
      header: (ctx) => _entete(type, personnel),
      footer: _piedDePage,
      build: (ctx) => _contenu(
        ctx,
        type: type,
        personnel: personnel,
        parcours: parcours,
        punitions: punitions,
        medical: medical,
        notations: notations,
        historique: historique,
        inclureMedical: inclureMedical,
      ),
    ));
    return doc.save();
  }

  // ---------------------------------------------------------------------------
  // Mise en page commune
  // ---------------------------------------------------------------------------
  static pw.Widget _entete(DocumentDossier type, Personnel p) {
    final identite = [
      (p.gradeLibelle ?? p.gradeCode ?? '').trim(),
      p.nomPrenoms.trim(),
    ].where((v) => v.isNotEmpty).join(' ');
    final colonne = pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(_unite,
            style: pw.TextStyle(
                fontSize: 12, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 2),
        pw.Text(_titreDocument(type),
            style: const pw.TextStyle(fontSize: 10)),
        if (identite.isNotEmpty)
          pw.Text(identite, style: const pw.TextStyle(fontSize: 10)),
      ],
    );
    final logo = _logo;
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 10),
      padding: const pw.EdgeInsets.only(bottom: 6),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.grey600, width: 0.8)),
      ),
      child: logo == null
          ? colonne
          : pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Image(logo, width: 38, height: 38),
                pw.SizedBox(width: 10),
                pw.Expanded(child: colonne),
              ],
            ),
    );
  }

  static pw.Widget _piedDePage(pw.Context ctx) {
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Text(
        'Généré le ${formatDateHeureFr(DateTime.now().toIso8601String())}'
        ' - page ${ctx.pageNumber}/${ctx.pagesCount}',
        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
      ),
    );
  }

  static pw.Widget _titreSection(String titre) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12, bottom: 4),
      padding: const pw.EdgeInsets.only(bottom: 2),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
            bottom: pw.BorderSide(color: PdfColors.grey500, width: 0.6)),
      ),
      child: pw.Text(titre,
          style:
              pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold)),
    );
  }

  static pw.Widget _aucune(String message) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 4),
      child: pw.Text(message,
          style: pw.TextStyle(
              fontSize: 9,
              fontStyle: pw.FontStyle.italic,
              color: PdfColors.grey700)),
    );
  }

  static pw.Widget _paragraphe(String libelle, String? valeur) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 5),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(libelle,
              style: pw.TextStyle(
                  fontSize: 9, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 1),
          pw.Text(_valeur(valeur), style: const pw.TextStyle(fontSize: 9)),
        ],
      ),
    );
  }

  static pw.Widget _tableau(
    pw.Context ctx, {
    required List<String> entetes,
    required List<List<dynamic>> lignes,
    Map<int, pw.TableColumnWidth>? largeurs,
  }) {
    return pw.TableHelper.fromTextArray(
      context: ctx,
      headers: entetes,
      data: lignes,
      headerStyle:
          pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
      cellStyle: const pw.TextStyle(fontSize: 8.5),
      headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
      headerAlignment: pw.Alignment.centerLeft,
      cellAlignment: pw.Alignment.topLeft,
      cellPadding: const pw.EdgeInsets.all(4),
      columnWidths: largeurs,
    );
  }

  static pw.Widget _identite(Personnel p) {
    final lignes = <List<String>>[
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
    ];
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(130),
        1: pw.FlexColumnWidth(1),
      },
      children: [
        for (final ligne in lignes)
          pw.TableRow(children: [
            pw.Container(
              color: PdfColors.grey100,
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(ligne[0],
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(ligne[1], style: const pw.TextStyle(fontSize: 9)),
            ),
          ]),
      ],
    );
  }

  static pw.Widget _signature() {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 28),
      child: pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text('Fait à ${AppUnit.localisation}, le ${formatDateFr(aujourdHui())}',
                style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 4),
            pw.Text('Le Commandant d\'Escadron',
                style:
                    pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 34),
            pw.Text('______________________________',
                style: const pw.TextStyle(fontSize: 9)),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Contenu par type de document
  // ---------------------------------------------------------------------------
  static List<pw.Widget> _contenu(
    pw.Context ctx, {
    required DocumentDossier type,
    required Personnel personnel,
    required List<DossierParcours> parcours,
    required List<DossierPunition> punitions,
    required List<DossierMedical> medical,
    required List<DossierNotation> notations,
    required List<EvenementDossier> historique,
    required bool inclureMedical,
  }) {
    switch (type) {
      case DocumentDossier.ficheSuivi:
        return _ficheSuivi(ctx, personnel, parcours, punitions, medical,
            notations, historique, inclureMedical);
      case DocumentDossier.rapportMhs:
        return _rapportMhs(ctx, personnel, notations);
      case DocumentDossier.ficheNotation:
        return _ficheNotation(personnel, notations);
      case DocumentDossier.historiqueMedical:
        return _historiqueMedical(ctx, personnel, medical, inclureMedical);
      case DocumentDossier.relevePunitions:
        return _relevePunitions(ctx, personnel, punitions);
      case DocumentDossier.parcoursQualifications:
        return _parcoursQualifications(ctx, personnel, parcours);
      case DocumentDossier.ficheIndividuelle:
        return _ficheIndividuelle(personnel);
    }
  }

  static List<pw.Widget> _ficheSuivi(
    pw.Context ctx,
    Personnel p,
    List<DossierParcours> parcours,
    List<DossierPunition> punitions,
    List<DossierMedical> medical,
    List<DossierNotation> notations,
    List<EvenementDossier> historique,
    bool inclureMedical,
  ) {
    final derniere = notations.isEmpty ? null : notations.first;
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Parcours, missions et qualifications'),
      if (parcours.isEmpty)
        _aucune('Aucune mission, stage ou qualification enregistrée.')
      else
        _tableau(
          ctx,
          entetes: const ['Date', 'Type', 'Libellé', 'Certificat', 'Lieu'],
          lignes: [
            for (final e in parcours)
              [
                formatDateFr(e.date),
                kTypesParcours[e.type] ?? '',
                _valeur(e.libelle),
                _valeur(e.certificat),
                _valeur(e.lieu),
              ],
          ],
          largeurs: const {
            0: pw.FixedColumnWidth(58),
            1: pw.FixedColumnWidth(62),
            2: pw.FlexColumnWidth(3),
            3: pw.FlexColumnWidth(2),
            4: pw.FlexColumnWidth(2),
          },
        ),
      _titreSection('Punitions'),
      if (punitions.isEmpty)
        _aucune('Aucune punition enregistrée.')
      else
        _tableau(
          ctx,
          entetes: const [
            'Date',
            'Motif',
            'Sanction',
            'Durée',
            'Autorité',
          ],
          lignes: [
            for (final e in punitions)
              [
                formatDateFr(e.date),
                _valeur(e.motif),
                _valeur(e.sanction),
                _valeur(e.duree),
                _valeur(e.autorite),
              ],
          ],
          largeurs: const {
            0: pw.FixedColumnWidth(58),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FixedColumnWidth(50),
            4: pw.FlexColumnWidth(2),
          },
        ),
      if (inclureMedical) ...[
        _titreSection('Dossier médical'),
        if (medical.isEmpty)
          _aucune('Aucune entrée médicale.')
        else
          _tableau(
            ctx,
            entetes: const [
              'Date',
              'Maladie',
              'Traitement',
              'Aptitude',
              'Médecin',
            ],
            lignes: [
              for (final e in medical)
                [
                  formatDateFr(e.date),
                  _valeur(e.maladie),
                  _valeur(e.traitement),
                  _valeur(e.aptitude),
                  _valeur(e.medecin),
                ],
            ],
            largeurs: const {
              0: pw.FixedColumnWidth(58),
              1: pw.FlexColumnWidth(2),
              2: pw.FlexColumnWidth(2),
              3: pw.FixedColumnWidth(70),
              4: pw.FlexColumnWidth(2),
            },
          ),
      ],
      _titreSection('Manière habituelle de servir et notations'),
      if (derniere != null) ...[
        if (_nonVide(derniere.forces))
          _paragraphe('Forces', derniere.forces),
        if (_nonVide(derniere.faiblesses))
          _paragraphe('Faiblesses', derniere.faiblesses),
        if (_nonVide(derniere.appreciation))
          _paragraphe('Appréciation', derniere.appreciation),
      ],
      if (notations.isEmpty)
        _aucune('Aucune notation mensuelle.')
      else
        _tableau(
          ctx,
          entetes: const ['Période', 'Note', 'Appréciation', 'Évaluateur'],
          lignes: [
            for (final e in notations)
              [
                libellePeriode(e.periode),
                noteSur20(e.note),
                _valeur(e.appreciation),
                _valeur(e.evaluateur),
              ],
          ],
          largeurs: const {
            0: pw.FixedColumnWidth(80),
            1: pw.FixedColumnWidth(48),
            2: pw.FlexColumnWidth(4),
            3: pw.FlexColumnWidth(2),
          },
        ),
      _titreSection('Historique personnel'),
      if (historique.isEmpty)
        _aucune('Aucun événement enregistré.')
      else
        _tableau(
          ctx,
          entetes: const ['Date', 'Catégorie', 'Événement', 'Détail'],
          lignes: [
            for (final e in historique)
              [
                formatDateFr(e.date),
                kCategoriesEvenement[e.categorie] ?? '',
                e.titre,
                _valeur(e.detail),
              ],
          ],
          largeurs: const {
            0: pw.FixedColumnWidth(58),
            1: pw.FixedColumnWidth(62),
            2: pw.FlexColumnWidth(3),
            3: pw.FlexColumnWidth(3),
          },
        ),
      _signature(),
    ];
  }

  static List<pw.Widget> _rapportMhs(
    pw.Context ctx,
    Personnel p,
    List<DossierNotation> notations,
  ) {
    final derniere = notations.isEmpty ? null : notations.first;
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Manière habituelle de servir'),
      if (derniere == null)
        _aucune('Aucune appréciation enregistrée.')
      else ...[
        _paragraphe('Forces', derniere.forces),
        _paragraphe('Faiblesses', derniere.faiblesses),
        _paragraphe('Appréciation générale', derniere.appreciation),
      ],
      _titreSection('Appréciations mensuelles'),
      if (notations.isEmpty)
        _aucune('Aucune notation mensuelle.')
      else
        _tableau(
          ctx,
          entetes: const ['Période', 'Note', 'Appréciation', 'Évaluateur'],
          lignes: [
            for (final e in notations)
              [
                libellePeriode(e.periode),
                noteSur20(e.note),
                _valeur(e.appreciation),
                _valeur(e.evaluateur),
              ],
          ],
        ),
      _signature(),
    ];
  }

  static List<pw.Widget> _ficheNotation(
    Personnel p,
    List<DossierNotation> notations,
  ) {
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Notations mensuelles'),
      if (notations.isEmpty) _aucune('Aucune notation enregistrée.'),
      for (final e in notations) ...[
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('${libellePeriode(e.periode)} - ${noteSur20(e.note)}',
                  style: pw.TextStyle(
                      fontSize: 10, fontWeight: pw.FontWeight.bold)),
              pw.Text('Date : ${formatDateFr(e.date)}',
                  style: const pw.TextStyle(fontSize: 9)),
            ],
          ),
        ),
        pw.SizedBox(height: 3),
        _paragraphe('Forces', e.forces),
        _paragraphe('Faiblesses', e.faiblesses),
        _paragraphe('Appréciation', e.appreciation),
        _paragraphe('Évaluateur', e.evaluateur),
        pw.Divider(color: PdfColors.grey400, height: 8),
      ],
      _signature(),
    ];
  }

  static List<pw.Widget> _historiqueMedical(
    pw.Context ctx,
    Personnel p,
    List<DossierMedical> medical,
    bool inclureMedical,
  ) {
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Historique médical'),
      if (!inclureMedical)
        _aucune('Accès au dossier médical non autorisé.')
      else if (medical.isEmpty)
        _aucune('Aucune entrée médicale enregistrée.')
      else
        _tableau(
          ctx,
          entetes: const [
            'Date',
            'Maladie',
            'Traitement',
            'Aptitude',
            'Médecin',
            'Informations',
          ],
          lignes: [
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
          largeurs: const {
            0: pw.FixedColumnWidth(55),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FixedColumnWidth(65),
            4: pw.FlexColumnWidth(2),
            5: pw.FlexColumnWidth(2),
          },
        ),
      if (inclureMedical) _signature(),
    ];
  }

  static List<pw.Widget> _relevePunitions(
    pw.Context ctx,
    Personnel p,
    List<DossierPunition> punitions,
  ) {
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Punitions et sanctions'),
      if (punitions.isEmpty)
        _aucune('Aucune punition enregistrée.')
      else
        _tableau(
          ctx,
          entetes: const [
            'Date',
            'Motif',
            'Sanction',
            'Durée',
            'Autorité',
            'Référence',
          ],
          lignes: [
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
          largeurs: const {
            0: pw.FixedColumnWidth(55),
            1: pw.FlexColumnWidth(2),
            2: pw.FlexColumnWidth(2),
            3: pw.FixedColumnWidth(48),
            4: pw.FlexColumnWidth(2),
            5: pw.FlexColumnWidth(2),
          },
        ),
      for (final e in punitions)
        if (_nonVide(e.observation)) _paragraphe('Observation', e.observation),
      _signature(),
    ];
  }

  static List<pw.Widget> _parcoursQualifications(
    pw.Context ctx,
    Personnel p,
    List<DossierParcours> parcours,
  ) {
    final groupes = <TypeParcours, List<DossierParcours>>{};
    for (final e in parcours) {
      groupes.putIfAbsent(e.type, () => []).add(e);
    }
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Parcours et qualifications'),
      if (parcours.isEmpty)
        _aucune('Aucune mission, stage ou qualification enregistrée.'),
      for (final type in TypeParcours.values)
        if (groupes[type]?.isNotEmpty ?? false) ...[
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 6, bottom: 2),
            child: pw.Text(kTypesParcours[type] ?? '',
                style: pw.TextStyle(
                    fontSize: 9.5, fontWeight: pw.FontWeight.bold)),
          ),
          _tableau(
            ctx,
            entetes: const [
              'Date',
              'Libellé',
              'Certificat',
              'Lieu',
              'Durée',
              'Observation',
            ],
            lignes: [
              for (final e in groupes[type]!)
                [
                  formatDateFr(e.date),
                  _valeur(e.libelle),
                  _valeur(e.certificat),
                  _valeur(e.lieu),
                  _valeur(e.duree),
                  _valeur(e.observation),
                ],
            ],
            largeurs: const {
              0: pw.FixedColumnWidth(55),
              1: pw.FlexColumnWidth(3),
              2: pw.FlexColumnWidth(2),
              3: pw.FlexColumnWidth(2),
              4: pw.FixedColumnWidth(50),
              5: pw.FlexColumnWidth(2),
            },
          ),
        ],
      _signature(),
    ];
  }

  static List<pw.Widget> _ficheIndividuelle(Personnel p) {
    final administratif = <List<String>>[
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
    ];
    final famille = <List<String>>[
      ['Situation matrimoniale', _valeur(p.situationMatrimonialeLibelle)],
      ['Conjoint', _valeur(p.nomConjoint)],
      ['Nombre d\'enfants', p.nombreEnfants?.toString() ?? '-'],
      ['Téléphone', _valeur(p.telephone)],
      ['Personne à appeler', _valeur(p.personneAppeler)],
      ['Habitation', _valeur(p.lieuHabitation)],
    ];
    return [
      _titreSection('Identification'),
      _identite(p),
      _titreSection('Données administratives'),
      _identiteDepuisLignes(administratif),
      _titreSection('Famille et contact'),
      _identiteDepuisLignes(famille),
      _titreSection('Formation et diplômes'),
      _identiteDepuisLignes([
        ['Diplôme militaire', _valeur(p.diplomeMilitaire)],
        ['Diplôme civil', _valeur(p.diplomeCivil)],
        ['Niveau d\'étude', _valeur(p.niveauEtude)],
        ['Promotion', _valeur(p.promotionClasse)],
      ]),
      pw.SizedBox(height: 18),
      pw.Text('Document généré par GPM-2EBC.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
    ];
  }

  static pw.Widget _identiteDepuisLignes(List<List<String>> lignes) {
    return pw.Table(
      border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
      columnWidths: const {
        0: pw.FixedColumnWidth(150),
        1: pw.FlexColumnWidth(1),
      },
      children: [
        for (final ligne in lignes)
          pw.TableRow(children: [
            pw.Container(
              color: PdfColors.grey100,
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(ligne[0],
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold)),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(4),
              child: pw.Text(ligne[1], style: const pw.TextStyle(fontSize: 9)),
            ),
          ]),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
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
}
