import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/models/document_dossier.dart';
import 'package:gpm_ebc/models/dossier_suivi.dart';
import 'package:gpm_ebc/models/personnel.dart';
import 'package:gpm_ebc/services/dossier_pdf_service.dart';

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
    ..statutLibelle = 'Présent'
    ..diplomeMilitaire = 'BEPC'
    ..diplomeCivil = 'BAC'
    ..niveauEtude = 'Secondaire'
    ..promotionClasse = '2020'
    ..telephone = '0700000000';

  final parcours = [
    DossierParcours(
      militaireId: 12,
      date: '2026-02-10',
      type: TypeParcours.stage,
      libelle: 'Stage de perfectionnement',
      certificat: 'Certificat de stage',
      lieu: 'Bouaké',
      duree: '3 mois',
      observation: 'Satisfaisant',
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
      medecin: 'Infirmerie',
      infos: 'Repos 3 jours',
    ),
  ];
  final notations = [
    DossierNotation(
      militaireId: 12,
      periode: '2026-04',
      note: 15.5,
      appreciation: 'Très bon élément',
      forces: 'Discipline',
      faiblesses: 'Discrétion',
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

  test('les libellés couvrent tous les documents', () {
    expect(kLibellesDocuments.length, DocumentDossier.values.length);
    expect(kDescriptionsDocuments.length, DocumentDossier.values.length);
    expect(documentMedical(DocumentDossier.historiqueMedical), isTrue);
    expect(documentMedical(DocumentDossier.ficheSuivi), isFalse);
  });

  test('le nom de fichier reprend le matricule et le type', () {
    final nom = DossierPdfService.nomFichier(
        DocumentDossier.ficheSuivi, personnel);
    expect(nom, contains('fiche_suivi'));
    expect(nom, contains('2e_012'));
    expect(nom, endsWith('.pdf'));
  });

  test('chaque document est produit en PDF', () async {
    for (final type in DocumentDossier.values) {
      final bytes = await DossierPdfService.construire(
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
      expect(String.fromCharCodes(bytes.take(4)), '%PDF',
          reason: 'en-tête PDF manquant: ${type.name}');
    }
  });
}
