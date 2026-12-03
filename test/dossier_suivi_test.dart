import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/models/dossier_suivi.dart';

void main() {
  group('DossierParcours', () {
    test('fromMap / toMap conservent les champs', () {
      final map = {
        'id': 7,
        'militaire_id': 42,
        'date': '2026-03-12',
        'date_fin': '2026-06-12',
        'type': 'STAGE',
        'libelle': 'Stage de chef de section',
        'certificat': 'Certificat de fin de stage',
        'lieu': 'Bouaké',
        'duree': '3 mois',
        'observation': 'Très bonne évaluation',
      };
      final e = DossierParcours.fromMap(map);
      expect(e.id, 7);
      expect(e.militaireId, 42);
      expect(e.type, TypeParcours.stage);
      expect(e.libelle, 'Stage de chef de section');
      expect(e.certificat, 'Certificat de fin de stage');
      expect(e.lieu, 'Bouaké');
      expect(e.duree, '3 mois');
      expect(e.dateFin, '2026-06-12');
      expect(e.toMap(avecId: true), map);
    });

    test('un type inconnu retombe sur mission', () {
      final e = DossierParcours.fromMap({
        'militaire_id': 1,
        'type': 'INCONNU',
        'libelle': 'X',
      });
      expect(e.type, TypeParcours.mission);
      expect(codeTypeParcours(TypeParcours.qualification), 'QUALIFICATION');
      expect(typeParcoursDepuis('qualification'), TypeParcours.qualification);
    });
  });

  group('DossierPunition', () {
    test('fromMap / toMap conservent les champs', () {
      final map = {
        'id': 3,
        'militaire_id': 9,
        'date': '2026-01-20',
        'motif': 'Retard',
        'sanction': '7 jours d’arrêt',
        'duree': '7 jours',
        'autorite': 'Commandant d’escadron',
        'reference': 'Décision 12/2026',
        'observation': 'Récidive',
      };
      final e = DossierPunition.fromMap(map);
      expect(e.id, 3);
      expect(e.motif, 'Retard');
      expect(e.sanction, '7 jours d’arrêt');
      expect(e.toMap(avecId: true), map);
    });
  });

  group('DossierMedical', () {
    test('fromMap / toMap conservent les champs', () {
      final map = {
        'id': 4,
        'militaire_id': 2,
        'date': '2026-02-05',
        'maladie': 'Paludisme',
        'traitement': 'Antipaludéens',
        'infos': 'Repos 5 jours',
        'aptitude': 'Apte temporairement',
        'medecin': 'Infirmerie',
      };
      final e = DossierMedical.fromMap(map);
      expect(e.maladie, 'Paludisme');
      expect(e.aptitude, 'Apte temporairement');
      expect(e.toMap(avecId: true), map);
    });
  });

  group('DossierNotation', () {
    test('fromMap / toMap conservent les champs et convertissent la note', () {
      final map = {
        'id': 1,
        'militaire_id': 5,
        'periode': '2026-05',
        'note': 15,
        'appreciation': 'Bonne manière de servir',
        'forces': 'Discipline',
        'faiblesses': 'Réservé',
        'evaluateur': 'Chef de peloton',
        'date': '2026-05-31',
      };
      final e = DossierNotation.fromMap(map);
      expect(e.note, 15.0);
      expect(e.forces, 'Discipline');
      expect(e.toMap(avecId: true), map);
    });

    test('noteSur20 formate les notes entières et décimales', () {
      expect(noteSur20(null), '');
      expect(noteSur20(14), '14 / 20');
      expect(noteSur20(14.0), '14 / 20');
      expect(noteSur20(14.5), '14.5 / 20');
    });
  });

  group('DossierDotation', () {
    test('fromMap / toMap conservent l\'arme et les tenues', () {
      final e = DossierDotation(
        id: 2,
        militaireId: 12,
        armeIndividuelle: 'AK-47 N° 12345',
        tenues: ['Tenue de combat', 'Tenue de sortie'],
      );
      final map = e.toMap(avecId: true);
      expect(map['tenues'], '["Tenue de combat","Tenue de sortie"]');
      final relu = DossierDotation.fromMap(map);
      expect(relu.id, 2);
      expect(relu.armeIndividuelle, 'AK-47 N° 12345');
      expect(relu.tenues, ['Tenue de combat', 'Tenue de sortie']);
      expect(relu.estVide, isFalse);
    });

    test('les anciennes valeurs texte restent lisibles', () {
      final d = DossierDotation.fromMap({
        'militaire_id': 1,
        'tenues': 'Tenue de combat\nTenue de sortie',
      });
      expect(d.tenues, ['Tenue de combat', 'Tenue de sortie']);
      expect(DossierDotation(militaireId: 1).estVide, isTrue);
    });
  });

  test('libellePeriode traduit AAAA-MM en mois français', () {
    expect(libellePeriode('2026-03'), 'mars 2026');
    expect(libellePeriode('2026-12'), 'décembre 2026');
    expect(libellePeriode(''), '');
    expect(libellePeriode('2026-13'), '2026-13');
    expect(libellePeriode('avril'), 'avril');
  });

  group('fusionnerHistorique', () {
    test('fusionne toutes les sources et trie du plus récent au plus ancien', () {
      final evenements = fusionnerHistorique(
        parcours: [
          DossierParcours(
            militaireId: 1,
            date: '2026-02-01',
            type: TypeParcours.mission,
            libelle: 'Mission de sécurisation',
            certificat: 'Attestation',
            lieu: 'Akouédo',
          ),
        ],
        punitions: [
          DossierPunition(
            militaireId: 1,
            date: '2026-01-15',
            motif: 'Retard',
            sanction: '3 jours',
          ),
        ],
        medical: [
          DossierMedical(
            militaireId: 1,
            date: '2026-03-10',
            maladie: 'Paludisme',
            traitement: 'Antipaludéens',
          ),
        ],
        notations: [
          DossierNotation(
            militaireId: 1,
            periode: '2026-04',
            note: 16,
            appreciation: 'Excellent',
            date: '2026-04-30',
          ),
        ],
        situations: const [
          EvenementDossier(
            date: '2025-12-20',
            categorie: CategorieEvenement.permission,
            titre: 'Permission',
            detail: 'Permission annuelle',
          ),
        ],
      );

      expect(evenements, hasLength(5));
      expect(
        evenements.map((e) => e.date).toList(),
        [
          '2026-04-30',
          '2026-03-10',
          '2026-02-01',
          '2026-01-15',
          '2025-12-20',
        ],
      );
      expect(evenements.first.categorie, CategorieEvenement.notation);
      expect(evenements.first.titre, 'Notation avril 2026');
      expect(evenements.first.detail, contains('16 / 20'));
      expect(evenements.last.categorie, CategorieEvenement.permission);

      final parcours = evenements
          .firstWhere((e) => e.categorie == CategorieEvenement.parcours);
      expect(parcours.titre, 'Mission : Mission de sécurisation');
      expect(parcours.detail, contains('Certificat : Attestation'));
      expect(parcours.detail, contains('Akouédo'));

      final medical = evenements
          .firstWhere((e) => e.categorie == CategorieEvenement.medical);
      expect(medical.titre, 'Maladie : Paludisme');
      expect(medical.detail, contains('Traitement : Antipaludéens'));
    });

    test('les entrées sans date sont classées en dernier', () {
      final evenements = fusionnerHistorique(
        parcours: [
          DossierParcours(
            militaireId: 1,
            libelle: 'Sans date',
          ),
          DossierParcours(
            militaireId: 1,
            date: '2026-01-01',
            libelle: 'Datée',
          ),
        ],
      );
      expect(evenements.first.date, '2026-01-01');
      expect(evenements.last.date, isNull);
    });

    test('une liste vide produit un historique vide', () {
      expect(fusionnerHistorique(), isEmpty);
    });
  });
}
