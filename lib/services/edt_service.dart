import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart';

/// Créneau d'un emploi du temps. Les listes [matieres] et [instructeurs]
/// sont alignées sur [EdtService.horairesParDefaut] (7 créneaux).
class EdtJour {
  EdtJour({
    required this.date,
    List<String>? matieres,
    List<String>? instructeurs,
  })  : matieres = matieres ?? List<String>.filled(EdtService.nbCreneaux, ''),
        instructeurs =
            instructeurs ?? List<String>.filled(EdtService.nbCreneaux, '');

  final DateTime date;
  List<String> matieres;
  List<String> instructeurs;

  EdtJour copie() => EdtJour(
        date: date,
        matieres: List<String>.of(matieres),
        instructeurs: List<String>.of(instructeurs),
      );
}

/// Données complètes d'un emploi du temps.
class EdtData {
  EdtData({
    required this.titre,
    required this.debut,
    required this.fin,
    required this.horaires,
    required this.jours,
  });

  final String titre;
  final DateTime debut;
  final DateTime fin;
  final List<String> horaires;
  final List<EdtJour> jours;
}

/// Génération d'un Emploi du Temps (EDT) au format du modèle
/// `EDT_model.docx` : en-tête, logo et pied de page conservés, tableau
/// entièrement reconstruit à partir des données du formulaire.
class EdtService {
  EdtService._();

  static const String templateAsset = 'assets/edt/EDT_model.docx';

  /// Modele de periode d'origine dans le template (a remplacer).
  static const String _modeleDebut = '19/01/2026';
  static const String _modeleFin = '30/01/2026';

  static const int nbCreneaux = 7;

  /// Créneaux prédéfinis, modifiables dans le formulaire.
  static const List<String> horairesParDefaut = [
    '06H15-07H30',
    '08H30-10H30',
    '10H30-12H30',
    '12H30-14H30',
    '14H30-16H00',
    '16H00-17H30',
    'NUIT',
  ];

  /// Créneaux affichés verticalement et fusionnés sur les deux lignes
  /// (déjeuner et nuit), comme dans le modèle.
  static const Set<int> slotsFusionnes = {3, 6};

  /// Suggestions d'activités issues du modèle, complétées de libellés usuels.
  static const List<String> suggestionsActivites = [
    'EPMS : FOOTING 4 KM',
    'TOPO : PRESENTATION DE LA BOUSSOLE SILVA',
    'TAC : LES ACTES REFLEXES:S’ORIENTER',
    'DEJEUNER',
    'ISTC : POSTURES-POSITIONS-CEVITAL',
    'DINER + REMEC',
    'EPMS : TRAVAIL CONTINU',
    'TAC : APPROCHE SOUS BLINDAGE',
    'EPMS : SPORT CO',
    'TAC : LES MISSIONS OFFENSIVES DU PCB',
    'SERVICE D’ASTREINTE',
    'EPMS : RENFORCEMENT MUSCULAIRE',
    'TAC : EXERCICE DE DEFENSE DE BASE',
    'CIED',
    'TAC : LES MISSIONS DEFENSIVES DU PCB',
    'EPMS : TIOR',
    'EPMS : SPORT COLLECTIF',
    'TOPO : ORIENTATION',
    'TAC : PATROUILLE',
    'REPOS',
  ];

  static const List<String> suggestionsInstructeurs = [
    'CDP',
    'CDU-CDP',
    'CB',
    'CDU',
    'CDT',
  ];

  static const List<String> _joursSemaine = [
    'LUNDI',
    'MARDI',
    'MERCREDI',
    'JEUDI',
    'VENDREDI',
    'SAMEDI',
    'DIMANCHE',
  ];

  /// Largeurs des 9 colonnes du modèle (en twips).
  static const List<int> _largeurs = [
    1119,
    1418,
    1417,
    2552,
    2551,
    609,
    2368,
    2410,
    581,
  ];

  static const String _bordures = '<w:tcBorders>'
      '<w:top w:val="single" w:sz="12" w:space="0" w:color="auto"/>'
      '<w:left w:val="single" w:sz="12" w:space="0" w:color="auto"/>'
      '<w:bottom w:val="single" w:sz="12" w:space="0" w:color="auto"/>'
      '<w:right w:val="single" w:sz="12" w:space="0" w:color="auto"/>'
      '</w:tcBorders>';

  /// Nom du jour en français (majuscules).
  static String nomJour(DateTime date) => _joursSemaine[date.weekday - 1];

  /// Date au format JJ/MM/AAAA.
  static String formatDate(DateTime date) {
    final j = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$j/$m/${date.year}';
  }

  /// Jours ouvrés (lundi-vendredi) compris entre [debut] et [fin].
  static List<DateTime> joursOuvres(DateTime debut, DateTime fin) {
    final resultat = <DateTime>[];
    var d = DateTime(debut.year, debut.month, debut.day);
    final f = DateTime(fin.year, fin.month, fin.day);
    while (!d.isAfter(f)) {
      if (d.weekday != DateTime.saturday && d.weekday != DateTime.sunday) {
        resultat.add(d);
      }
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return resultat;
  }

  /// Génère le document Word complet et retourne ses octets.
  static Future<Uint8List> genererEdt(EdtData data) async {
    final asset = await rootBundle.load(templateAsset);
    final source = asset.buffer.asUint8List();

    final entree = ZipDecoder().decodeBytes(source);
    String documentXml = '';
    for (final f in entree) {
      if (f.name == 'word/document.xml') {
        documentXml = utf8.decode(f.content as List<int>);
        break;
      }
    }

    var xml = documentXml;
    // En-tête : titre et dates de période (occurrences dans les zones de texte).
    xml = xml.replaceAll('EMPLOI DU TEMPS', _xmlEscape(data.titre));
    xml = xml.replaceAll(_modeleDebut, _xmlEscape(formatDate(data.debut)));
    xml = xml.replaceAll(_modeleFin, _xmlEscape(formatDate(data.fin)));
    // Tableau : reconstruit intégralement à partir des données.
    xml = remplacerTable(xml, data);

    final sortie = Archive();
    for (final f in entree) {
      if (f.name == 'word/document.xml') {
        final contenu = utf8.encode(xml);
        sortie.addFile(ArchiveFile(f.name, contenu.length, contenu));
      } else {
        sortie.addFile(f);
      }
    }

    final encode = ZipEncoder().encode(sortie);
    return Uint8List.fromList(encode ?? <int>[]);
  }

  /// Remplace le tableau du modèle par le tableau généré.
  static String remplacerTable(String documentXml, EdtData data) {
    final debut = documentXml.indexOf('<w:tbl>');
    if (debut < 0) return documentXml;
    final fin = documentXml.indexOf('</w:tbl>', debut);
    if (fin < 0) return documentXml;
    return documentXml.substring(0, debut) +
        construireTableXml(data) +
        documentXml.substring(fin + 8);
  }

  /// Construit le XML complet du tableau (en-tête + 2 lignes par jour).
  static String construireTableXml(EdtData data) {
    final sb = StringBuffer();
    sb.write(
      '<w:tbl><w:tblPr>'
      '<w:tblStyle w:val="Grilledutableau"/>'
      '<w:tblpPr w:leftFromText="141" w:rightFromText="141" '
      'w:vertAnchor="text" w:horzAnchor="margin" w:tblpY="791"/>'
      '<w:tblW w:w="15025" w:type="dxa"/>'
      '<w:tblLayout w:type="fixed"/>'
      '<w:tblLook w:val="04A0" w:firstRow="1" w:lastRow="0" '
      'w:firstColumn="1" w:lastColumn="0" w:noHBand="0" w:noVBand="1"/>'
      '</w:tblPr>',
    );

    sb.write('<w:tblGrid>');
    for (final largeur in _largeurs) {
      sb.write('<w:gridCol w:w="$largeur"/>');
    }
    sb.write('</w:tblGrid>');

    // Ligne d'en-tête : 2 cellules vides + les 7 créneaux.
    sb.write('<w:tr><w:trPr><w:trHeight w:val="257"/></w:trPr>');
    sb.write(_cellule(largeur: _largeurs[0]));
    sb.write(_cellule(largeur: _largeurs[1]));
    for (var i = 0; i < nbCreneaux; i++) {
      sb.write(_cellule(
        largeur: _largeurs[2 + i],
        texte: _valeur(data.horaires, i),
        gras: true,
      ));
    }
    sb.write('</w:tr>');

    for (final jour in data.jours) {
      // Ligne MATIERES.
      sb.write('<w:tr><w:trPr><w:trHeight w:val="360"/></w:trPr>');
      sb.write(_cellule(
        largeur: _largeurs[0],
        texte: '${nomJour(jour.date)}\n${formatDate(jour.date)}',
        gras: true,
        fusion: 'restart',
      ));
      sb.write(_cellule(largeur: _largeurs[1], texte: 'MATIERES'));
      for (var i = 0; i < nbCreneaux; i++) {
        final fusion = slotsFusionnes.contains(i);
        sb.write(_cellule(
          largeur: _largeurs[2 + i],
          texte: _valeur(jour.matieres, i),
          gras: true,
          fusion: fusion ? 'restart' : null,
          directionVerticale: fusion,
        ));
      }
      sb.write('</w:tr>');

      // Ligne INSTRUCTEURS.
      sb.write('<w:tr><w:trPr><w:trHeight w:val="240"/></w:trPr>');
      sb.write(_cellule(largeur: _largeurs[0], fusion: 'continue'));
      sb.write(_cellule(largeur: _largeurs[1], texte: 'INSTRUCTEURS'));
      for (var i = 0; i < nbCreneaux; i++) {
        final fusion = slotsFusionnes.contains(i);
        sb.write(_cellule(
          largeur: _largeurs[2 + i],
          texte: fusion ? '' : _valeur(jour.instructeurs, i),
          fusion: fusion ? 'continue' : null,
        ));
      }
      sb.write('</w:tr>');
    }

    sb.write('</w:tbl>');
    return sb.toString();
  }

  static String _cellule({
    required int largeur,
    String texte = '',
    bool gras = false,
    String? fusion,
    bool directionVerticale = false,
  }) {
    final sb = StringBuffer('<w:tc><w:tcPr>');
    sb.write('<w:tcW w:w="$largeur" w:type="dxa"/>');
    if (fusion == 'restart') {
      sb.write('<w:vMerge w:val="restart"/>');
    } else if (fusion == 'continue') {
      sb.write('<w:vMerge/>');
    }
    if (directionVerticale) {
      sb.write('<w:textDirection w:val="btLr"/>');
    }
    sb.write(_bordures);
    sb.write('<w:vAlign w:val="center"/></w:tcPr>');

    if (texte.isEmpty) {
      sb.write(_paragraphe('', gras: gras));
    } else {
      for (final ligne in texte.split('\n')) {
        sb.write(_paragraphe(ligne, gras: gras));
      }
    }
    sb.write('</w:tc>');
    return sb.toString();
  }

  static String _paragraphe(String texte, {required bool gras}) {
    final rPr = '<w:rPr>'
        '<w:rFonts w:ascii="Times New Roman" w:hAnsi="Times New Roman" '
        'w:cs="Times New Roman"/>'
        '${gras ? '<w:b/>' : ''}'
        '<w:sz w:val="14"/><w:szCs w:val="14"/>'
        '</w:rPr>';
    final run = texte.isEmpty
        ? ''
        : '<w:r>$rPr<w:t xml:space="preserve">${_xmlEscape(texte)}</w:t></w:r>';
    return '<w:p><w:pPr><w:spacing w:after="0"/><w:jc w:val="center"/>'
        '$rPr</w:pPr>$run</w:p>';
  }

  static String _valeur(List<String> liste, int index) =>
      index >= 0 && index < liste.length ? liste[index] : '';

  static String _xmlEscape(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;');
}
