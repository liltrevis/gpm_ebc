import 'package:flutter_test/flutter_test.dart';

import 'package:gpm_ebc/core/champs_personnel.dart';
import 'package:gpm_ebc/core/criteres_personnel.dart';
import 'package:gpm_ebc/models/personnel.dart';

Personnel _p({
  required String nom,
  String? mugfci,
  String? lieuHabitation,
  int? nombreEnfants,
}) {
  return Personnel(
    nomPrenoms: nom,
    mugfci: mugfci,
    lieuHabitation: lieuHabitation,
    nombreEnfants: nombreEnfants,
    disponible: true,
  );
}

ChampPersonnel _champ(String libelle) {
  final champ = champParLibelle(libelle);
  if (champ == null) throw StateError('champ $libelle introuvable');
  return champ;
}

void main() {
  group('CriterePersonnel.estVide', () {
    test('retient les fiches sans MUGEFCI', () {
      final critere = CriterePersonnel(
        champ: _champ('MUGEFCI'),
        operateur: OperateurCritere.estVide,
      );
      expect(critere.evalue(_p(nom: 'A')), isTrue);
      expect(critere.evalue(_p(nom: 'B', mugfci: '123')), isFalse);
    });

    test("n'est pas vide retient les fiches renseignees", () {
      final critere = CriterePersonnel(
        champ: _champ('MUGEFCI'),
        operateur: OperateurCritere.nEstPasVide,
      );
      expect(critere.evalue(_p(nom: 'A')), isFalse);
      expect(critere.evalue(_p(nom: 'B', mugfci: '123')), isTrue);
    });
  });

  group('CriterePersonnel.contient', () {
    test('ignore la casse et les accents', () {
      final critere = CriterePersonnel(
        champ: _champ("LIEU D'HABITATION"),
        operateur: OperateurCritere.contient,
        valeur: 'yopougon',
      );
      expect(critere.evalue(_p(nom: 'A', lieuHabitation: 'Yopougon')), isTrue);
      expect(
        critere.evalue(_p(nom: 'B', lieuHabitation: 'YOPOUGON ATTIE')),
        isTrue,
      );
      expect(critere.evalue(_p(nom: 'C', lieuHabitation: 'Cocody')), isFalse);
    });

    test('ne contient pas est inverse', () {
      final critere = CriterePersonnel(
        champ: _champ("LIEU D'HABITATION"),
        operateur: OperateurCritere.neContientPas,
        valeur: 'yopougon',
      );
      expect(critere.evalue(_p(nom: 'A', lieuHabitation: 'Yopougon')), isFalse);
      expect(critere.evalue(_p(nom: 'C', lieuHabitation: 'Cocody')), isTrue);
    });

    test('commence par compare le debut normalise', () {
      final critere = CriterePersonnel(
        champ: _champ("LIEU D'HABITATION"),
        operateur: OperateurCritere.commencePar,
        valeur: 'yop',
      );
      expect(critere.evalue(_p(nom: 'A', lieuHabitation: 'Yopougon')), isTrue);
      expect(critere.evalue(_p(nom: 'B', lieuHabitation: 'Cocody')), isFalse);
    });
  });

  group('CriterePersonnel numerique', () {
    test('superieur et inferieur comparent les nombres', () {
      final champ = _champ("NBRE D'ENFANT");
      final sup = CriterePersonnel(
        champ: champ,
        operateur: OperateurCritere.superieur,
        valeur: '2',
      );
      final inf = CriterePersonnel(
        champ: champ,
        operateur: OperateurCritere.inferieur,
        valeur: '2',
      );
      final p3 = _p(nom: 'A', nombreEnfants: 3);
      final p1 = _p(nom: 'B', nombreEnfants: 1);
      expect(sup.evalue(p3), isTrue);
      expect(sup.evalue(p1), isFalse);
      expect(inf.evalue(p1), isTrue);
      expect(inf.evalue(p3), isFalse);
    });
  });

  group('FiltrePersonnel', () {
    final membres = [
      _p(nom: 'Sans Mugefci Yopougon', lieuHabitation: 'Yopougon'),
      _p(nom: 'Avec Mugefci Yopougon', mugfci: 'M1', lieuHabitation: 'Yopougon'),
      _p(nom: 'Sans Mugefci Cocody', lieuHabitation: 'Cocody'),
    ];

    final sansMugefci = CriterePersonnel(
      champ: _champ('MUGEFCI'),
      operateur: OperateurCritere.estVide,
    );
    final yopougon = CriterePersonnel(
      champ: _champ("LIEU D'HABITATION"),
      operateur: OperateurCritere.contient,
      valeur: 'Yopougon',
    );

    test('ET exige toutes les conditions', () {
      final filtre = FiltrePersonnel(
        conjonction: ConjonctionCritere.et,
        criteres: [sansMugefci, yopougon],
      );
      expect(
        filtre.appliquer(membres).map((p) => p.nomPrenoms),
        ['Sans Mugefci Yopougon'],
      );
    });

    test('OU retient au moins une condition', () {
      final filtre = FiltrePersonnel(
        conjonction: ConjonctionCritere.ou,
        criteres: [sansMugefci, yopougon],
      );
      expect(
        filtre.appliquer(membres).map((p) => p.nomPrenoms),
        [
          'Sans Mugefci Yopougon',
          'Avec Mugefci Yopougon',
          'Sans Mugefci Cocody',
        ],
      );
    });

    test('un filtre vide retient tout le monde', () {
      const filtre = FiltrePersonnel();
      expect(filtre.appliquer(membres).length, membres.length);
    });
  });

  group('serialisation JSON', () {
    test('aller-retour conserve les criteres et la conjonction', () {
      final filtre = FiltrePersonnel(
        conjonction: ConjonctionCritere.ou,
        criteres: [
          CriterePersonnel(
            champ: _champ('MUGEFCI'),
            operateur: OperateurCritere.estVide,
          ),
          CriterePersonnel(
            champ: _champ("LIEU D'HABITATION"),
            operateur: OperateurCritere.contient,
            valeur: 'Yopougon',
          ),
        ],
      );
      final relu = FiltrePersonnel.fromJson(filtre.toJson());
      expect(relu, isNotNull);
      expect(relu!.conjonction, ConjonctionCritere.ou);
      expect(relu.criteres.length, 2);
      expect(relu.criteres.first.champ.libelle, 'MUGEFCI');
      expect(relu.criteres.last.operateur, OperateurCritere.contient);
      expect(relu.criteres.last.valeur, 'Yopougon');
      expect(relu.resume, filtre.resume);
    });

    test('ignore les champs inconnus', () {
      final relu = FiltrePersonnel.fromJson({
        'conjonction': 'et',
        'criteres': [
          {'champ': 'INCONNU', 'operateur': 'egal', 'valeur': 'x'},
          {'champ': 'MUGEFCI', 'operateur': 'estVide', 'valeur': ''},
        ],
      });
      expect(relu, isNotNull);
      expect(relu!.criteres.length, 1);
      expect(relu.criteres.first.champ.libelle, 'MUGEFCI');
    });
  });

  group('resumes', () {
    test('resume un critere sans valeur', () {
      final critere = CriterePersonnel(
        champ: _champ('MUGEFCI'),
        operateur: OperateurCritere.estVide,
      );
      expect(critere.resume, 'MUGEFCI est vide');
    });

    test('resume un filtre combine', () {
      final filtre = FiltrePersonnel(
        conjonction: ConjonctionCritere.et,
        criteres: [
          CriterePersonnel(
            champ: _champ('MUGEFCI'),
            operateur: OperateurCritere.estVide,
          ),
          CriterePersonnel(
            champ: _champ("LIEU D'HABITATION"),
            operateur: OperateurCritere.contient,
            valeur: 'Yopougon',
          ),
        ],
      );
      expect(
        filtre.resume,
        "MUGEFCI est vide ET LIEU D'HABITATION contient \"Yopougon\"",
      );
    });
  });

  group('operateursPourChamp', () {
    test('un champ texte propose contient et commence par', () {
      final operateurs = operateursPourChamp(_champ("LIEU D'HABITATION"));
      expect(operateurs, contains(OperateurCritere.contient));
      expect(operateurs, contains(OperateurCritere.commencePar));
      expect(operateurs, isNot(contains(OperateurCritere.superieur)));
    });

    test('un champ date ne propose pas contient', () {
      final operateurs = operateursPourChamp(_champ('DATE DE NAISSANCE'));
      expect(operateurs, contains(OperateurCritere.superieur));
      expect(operateurs, isNot(contains(OperateurCritere.contient)));
    });
  });
}
