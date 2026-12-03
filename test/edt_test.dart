import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/services/edt_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  EdtJour jour(
    DateTime date,
    List<String> matieres,
    List<String> instructeurs,
  ) =>
      EdtJour(
        date: date,
        matieres: matieres,
        instructeurs: instructeurs,
      );

  EdtData exemple() => EdtData(
        titre: 'EMPLOI DU TEMPS TEST',
        debut: DateTime(2026, 1, 21),
        fin: DateTime(2026, 1, 23),
        horaires: List<String>.of(EdtService.horairesParDefaut),
        jours: [
          jour(
            DateTime(2026, 1, 21),
            [
              'EPMS : FOOTING 4 KM',
              'TOPO : PRESENTATION DE LA BOUSSOLE SILVA',
              'TAC : LES ACTES REFLEXES:S’ORIENTER',
              'DEJEUNER',
              'ISTC : POSTURES-POSITIONS-CEVITAL',
              '',
              'DINER + REMEC',
            ],
            ['CDP', 'CDU-CDP', 'CDU-CDP', '', 'CDU-CDP', '', ''],
          ),
          jour(
            DateTime(2026, 1, 22),
            [
              'EPMS : TRAVAIL CONTINU',
              'TAC : APPROCHE SOUS BLINDAGE',
              '',
              'DEJEUNER',
              'TAC : APPROCHE SOUS BLINDAGE',
              '',
              '',
            ],
            ['CDP', 'CDU-CDP', '', '', 'CDU-CDP', '', ''],
          ),
          jour(
            DateTime(2026, 1, 23),
            [
              'EPMS : SPORT CO',
              'TAC : LES MISSIONS OFFENSIVES DU PCB',
              '',
              'DEJEUNER',
              'SERVICE D’ASTREINTE',
              '',
              '',
            ],
            ['CDP', 'CDP', '', '', 'CDU', '', ''],
          ),
        ],
      );

  test('joursOuvres ne retient que lundi-vendredi', () {
    final jours = EdtService.joursOuvres(
      DateTime(2026, 1, 21),
      DateTime(2026, 1, 26),
    );
    expect(jours.length, 4);
    expect(EdtService.nomJour(jours.first), 'MERCREDI');
    expect(EdtService.nomJour(jours[2]), 'VENDREDI');
    expect(EdtService.nomJour(jours.last), 'LUNDI');
    expect(EdtService.formatDate(jours.first), '21/01/2026');
  });

  test('construireTableXml produit en-tete, jours et deux lignes par jour', () {
    final data = exemple();
    final xml = EdtService.construireTableXml(data);
    expect('<w:tr>'.allMatches(xml).length, 1 + 2 * data.jours.length);
    expect(xml, contains('06H15-07H30'));
    expect(xml, contains('MERCREDI'));
    expect(xml, contains('21/01/2026'));
    expect(xml, contains('EPMS : FOOTING 4 KM'));
    expect(xml, contains('INSTRUCTEURS'));
    expect(xml, contains('CDU-CDP'));
    expect(xml, contains('<w:textDirection w:val="btLr"/>'));
  });

  test('les caracteres speciaux sont echappes', () {
    final data = exemple();
    data.jours.first.matieres[0] = 'TEST & < > " \'';
    final xml = EdtService.construireTableXml(data);
    expect(xml, contains('TEST &amp; &lt; &gt; &quot; &apos;'));
  });

  test('remplacerTable ne touche pas au reste du document', () {
    const avant =
        '<w:body>EN-TETE<w:tbl><w:tr>MODELE</w:tr></w:tbl>PIED</w:body>';
    final xml = EdtService.remplacerTable(avant, exemple());
    expect(xml, startsWith('<w:body>EN-TETE'));
    expect(xml, endsWith('PIED</w:body>'));
    expect(xml, isNot(contains('MODELE')));
    expect(xml, contains('MERCREDI'));
  });

  test('genererEdt produit un docx valide et complet', () async {
    final data = exemple();
    final bytes = await EdtService.genererEdt(data);
    expect(bytes, isNotEmpty);

    final archive = ZipDecoder().decodeBytes(bytes);
    final document = archive.files.firstWhere(
      (f) => f.name == 'word/document.xml',
    );
    final xml = utf8.decode(document.content as List<int>);

    // L'en-tete garde le modele, mais titre et periode sont remplaces.
    expect(xml, contains('EMPLOI DU TEMPS TEST'));
    expect(xml, isNot(contains('19/01/2026')));
    expect(xml, isNot(contains('30/01/2026')));

    // Le tableau est entierement regenere avec les donnees du formulaire.
    expect(xml, contains('MERCREDI'));
    expect(xml, contains('JEUDI'));
    expect(xml, contains('VENDREDI'));
    expect(xml, contains('EPMS : FOOTING 4 KM'));
    expect(xml, contains('TAC : APPROCHE SOUS BLINDAGE'));
    expect(xml, contains('SERVICE D’ASTREINTE'));
    expect('<w:tr>'.allMatches(xml).length, 1 + 2 * data.jours.length);
  });
}
