import '../models/personnel.dart';
import 'constants.dart';

/// Resume affiche en haut de l'onglet Effectifs.
/// X = Officiers, Y = Sous-officiers, Z = Militaires du rang.
class EffectifsResume {
  final int total;
  final int x;
  final int y;
  final int z;

  const EffectifsResume({
    required this.total,
    required this.x,
    required this.y,
    required this.z,
  });

  factory EffectifsResume.from(Iterable<Personnel> personnes) {
    final liste = personnes.toList();
    var x = 0;
    var y = 0;
    var z = 0;
    for (final p in liste) {
      switch (categorieDepuisGrade(p.gradeCode)) {
        case 'OFF':
          x++;
          break;
        case 'S-OFF':
          y++;
          break;
        case 'MDR':
          z++;
          break;
      }
    }
    return EffectifsResume(total: liste.length, x: x, y: y, z: z);
  }
}
