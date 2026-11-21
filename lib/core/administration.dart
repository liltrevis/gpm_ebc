import '../models/personnel.dart';
import 'constants.dart';

/// Regles de nomination de l'administration (officiers uniquement).
class Administration {
  Administration._();

  /// Vrai si le militaire est un officier (catalogue des grades).
  static bool estOfficier(Personnel p) =>
      categorieDepuisGrade(p.gradeCode) == 'OFF';

  /// Ordre hierarchique : plus grand = grade plus eleve.
  static int ordreGrade(Personnel p) => kGradeOrdre[p.gradeCode] ?? 999;

  /// Libelle affiche dans les listes de nomination (« CNE KOFFI ... »).
  static String libelle(Personnel p) =>
      '${p.gradeCode ?? ''} ${p.nomPrenoms}'.trim();

  /// Tri du plus haut grade vers le plus bas, puis par nom.
  static List<Personnel> trier(Iterable<Personnel> militaires) {
    final liste = militaires.toList()
      ..sort((a, b) {
        final o = ordreGrade(b).compareTo(ordreGrade(a));
        if (o != 0) return o;
        return a.nomPrenoms.compareTo(b.nomPrenoms);
      });
    return liste;
  }

  /// Officiers d'une liste, du plus haut grade vers le plus bas.
  static List<Personnel> officiers(Iterable<Personnel> militaires) =>
      trier(militaires.where(estOfficier));

  /// Officier propose par defaut : le plus haut grade du peloton demande,
  /// ou le plus haut grade de l'escadron si le peloton n'a pas d'officier.
  static Personnel? officierParDefaut(
    Iterable<Personnel> officiers, {
    int? sectionId,
  }) {
    final candidats = Administration.officiers(officiers);
    if (candidats.isEmpty) return null;
    if (sectionId == null) return candidats.first;
    final duPeloton =
        candidats.where((p) => p.sectionId == sectionId).toList();
    return duPeloton.isEmpty ? candidats.first : duPeloton.first;
  }
}
