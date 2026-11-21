import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/core/administration.dart';
import 'package:gpm_ebc/models/personnel.dart';

Personnel _militaire(String nom, String grade, int sectionId) {
  final p = Personnel(nomPrenoms: nom);
  p.gradeCode = grade;
  p.sectionId = sectionId;
  return p;
}

void main() {
  group('Administration', () {
    test('ne retient que les officiers', () {
      final officiers = Administration.officiers([
        _militaire('KOUKOUGNON GBEYERE', 'MDC', 1),
        _militaire('KOFFI KPANGNI', 'CNE', 1),
        _militaire('ALLECHI KAUDJIS', 'LTN', 3),
      ]);
      expect(officiers.map((p) => p.nomPrenoms), [
        'KOFFI KPANGNI',
        'ALLECHI KAUDJIS',
      ]);
    });

    test('le commandant propose est le grade le plus eleve', () {
      final plusHaut = Administration.officierParDefaut([
        _militaire('ALLECHI KAUDJIS', 'LTN', 3),
        _militaire('KOFFI KPANGNI', 'CNE', 1),
        _militaire('DOSSOU PIERRE', 'SLT', 4),
      ]);
      expect(plusHaut?.nomPrenoms, 'KOFFI KPANGNI');
    });

    test('le chef propose est le plus haut grade du peloton demande', () {
      final candidats = [
        _militaire('ALLECHI KAUDJIS', 'LTN', 3),
        _militaire('KABLAN GEORGES', 'SLT', 3),
        _militaire('MAMBO GUY', 'LTN', 2),
      ];
      expect(
        Administration.officierParDefaut(candidats, sectionId: 3)?.nomPrenoms,
        'ALLECHI KAUDJIS',
      );
      expect(
        Administration.officierParDefaut(candidats, sectionId: 2)?.nomPrenoms,
        'MAMBO GUY',
      );
      expect(
        Administration.officierParDefaut(candidats, sectionId: 99)?.nomPrenoms,
        'ALLECHI KAUDJIS',
        reason: 'Un peloton sans officier retombe sur le grade le plus eleve.',
      );
    });

    test('le libelle de nomination contient le grade', () {
      expect(
        Administration.libelle(_militaire('KOFFI KPANGNI', 'CNE', 1)),
        'CNE KOFFI KPANGNI',
      );
    });
  });
}
