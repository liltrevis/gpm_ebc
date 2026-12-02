import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/models/document_dossier.dart';
import 'package:gpm_ebc/models/dossier_suivi.dart';
import 'package:gpm_ebc/models/personnel.dart';
import 'package:gpm_ebc/services/dossier_word_service.dart';
import 'package:xml/xml.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final personnel = Personnel(
    id: 12,
    nomPrenoms: 'KOUAME JEAN',
    matricule: '2E-012',
    dateNaissance: '1995-04-18',
    lieuNaissance: 'Abidjan',
  )
    ..gradeLibelle = 'Sergent'
    ..categorieLibelle = 'Sous-officier'
    ..sectionLibelle = '2e Peloton'
    ..fonctionLibelle = 'Chef d\'équipe'
    ..statutLibelle = 'Présent';

  final parcours = [
    DossierParcours(
      militaireId: 12,
      date: '2026-02-10',
      type: TypeParcours.stage,
      libelle: 'Stage de perfectionnement',
      certificat: 'Certificat de stage',
      lieu: 'Bouaké',
    ),
  ];
  final punitions = [
    DossierPunition(
      militaireId: 12,
      date: '2026-01-05',
      motif: 'Retard',
      sanction: '3 jours d\'arrêt',
      autorite: 'Commandant',
    ),
  ];
  final medical = [
    DossierMedical(
      militaireId: 12,
      date: '2026-03-02',
      maladie: 'Paludisme',
      traitement: 'Antipaludéens',
      aptitude: 'Apte',
    ),
  ];
  final notations = [
    DossierNotation(
      militaireId: 12,
      periode: '2026-04',
      note: 15.5,
      appreciation: 'Très bon élément',
      forces: 'Discipline',
      evaluateur: 'Chef de peloton',
      date: '2026-04-30',
    ),
  ];
  const historique = [
    EvenementDossier(
      date: '2025-12-20',
      categorie: CategorieEvenement.permission,
      titre: 'Permission',
      detail: 'Permission annuelle',
    ),
  ];

  String documentXml(List<int> bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final doc = archive.files.firstWhere((f) => f.name == 'word/document.xml');
    return utf8.decode(doc.content as List<int>);
  }

  test('le nom de fichier Word reprend le matricule et le type', () {
    final nom =
        DossierWordService.nomFichier(DocumentDossier.ficheSuivi, personnel);
    expect(nom, contains('fiche_suivi'));
    expect(nom, contains('2e_012'));
    expect(nom, endsWith('.docx'));
  });

  test('chaque document est produit en Word', () async {
    for (final type in DocumentDossier.values) {
      final bytes = await DossierWordService.construire(
        type: type,
        personnel: personnel,
        parcours: parcours,
        punitions: punitions,
        medical: medical,
        notations: notations,
        historique: historique,
        inclureMedical: true,
      );
      expect(bytes.length, greaterThan(500),
          reason: 'document vide: ${type.name}');
      expect(String.fromCharCodes(bytes.take(2)), 'PK',
          reason: 'archive Word manquante: ${type.name}');
      final xml = documentXml(bytes);
      XmlDocument.parse(xml);
      expect(xml, contains('KOUAME JEAN'),
          reason: 'identité absente: ${type.name}');
    }
  });

  test('le médical est masqué sans autorisation', () async {
    final fiche = await DossierWordService.construire(
      type: DocumentDossier.ficheSuivi,
      personnel: personnel,
      medical: medical,
      inclureMedical: false,
    );
    expect(documentXml(fiche), isNot(contains('Paludisme')));

    final medicalDoc = await DossierWordService.construire(
      type: DocumentDossier.historiqueMedical,
      personnel: personnel,
      medical: medical,
      inclureMedical: false,
    );
    expect(documentXml(medicalDoc), contains('non autorisé'));
    expect(documentXml(medicalDoc), isNot(contains('Paludisme')));
  });
}
