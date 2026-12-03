import '../models/personnel.dart';
import 'constants.dart';

/// Regles de nomination de l'administration.
///
/// Les chefs de peloton sont normalement des officiers. Certains pelotons
/// sont toutefois commandes par un sous-officier designe : ces titulaires
/// doivent aussi apparaitre dans l'administration.
class Administration {
  Administration._();

  /// Noms (ou fragments de nom) des sous-officiers designes chefs de peloton.
  static const List<String> _chefsDesignes = <String>[
    "N'GUESSAN YAO CHARLES",
    'GUIMADJA OGOUBRI',
  ];

  /// Vrai si le militaire est un officier (catalogue des grades).
  static bool estOfficier(Personnel p) =>
      categorieDepuisGrade(p.gradeCode) == 'OFF';

  /// Vrai si le militaire est un chef de peloton designe, meme s'il n'est
  /// pas officier.
  static bool estChefDesigne(Personnel p) {
    final nom = p.nomPrenoms.toUpperCase();
    return _chefsDesignes.any(nom.contains);
  }

  /// Vrai si le militaire peut figurer dans l'administration : officier ou
  /// chef de peloton designe.
  static bool estAdministrateur(Personnel p) =>
      estOfficier(p) || estChefDesigne(p);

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

  /// Administrateurs d'une liste (officiers et chefs designes). Les officiers
  /// passent avant les chefs designes non-officiers, puis tri par grade.
  static List<Personnel> administrateurs(Iterable<Personnel> militaires) {
    final liste = militaires.where(estAdministrateur).toList()
      ..sort((a, b) {
        final ao = estOfficier(a) ? 0 : 1;
        final bo = estOfficier(b) ? 0 : 1;
        if (ao != bo) return ao.compareTo(bo);
        final o = ordreGrade(b).compareTo(ordreGrade(a));
        if (o != 0) return o;
        return a.nomPrenoms.compareTo(b.nomPrenoms);
      });
    return liste;
  }

  /// Administrateur propose par defaut : le plus haut grade du peloton
  /// demande, ou le plus haut grade de l'escadron si le peloton n'en a pas.
  static Personnel? officierParDefaut(
    Iterable<Personnel> officiers, {
    int? sectionId,
  }) {
    final candidats = Administration.administrateurs(officiers);
    if (candidats.isEmpty) return null;
    if (sectionId == null) return candidats.first;
    final duPeloton =
        candidats.where((p) => p.sectionId == sectionId).toList();
    return duPeloton.isEmpty ? candidats.first : duPeloton.first;
  }
}
