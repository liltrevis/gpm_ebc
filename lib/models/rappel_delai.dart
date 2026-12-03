import '../core/echeances.dart' as ech;

/// Origine d'un rappel de délai (rubrique de l'application).
enum OrigineRappel { position, service, parcours }

/// Enregistrement vers lequel navigue un rappel.
enum CibleRappel { personnel, service }

/// Rappel d'un délai renseigné dans une rubrique de l'application.
///
/// [id] est stable pour un même enregistrement et un même délai : il sert de
/// clé pour mémoriser l'état « exploité / non exploité ».
class RappelDelai {
  const RappelDelai({
    required this.id,
    required this.titre,
    required this.rubrique,
    required this.echeance,
    required this.origine,
    required this.cible,
    required this.cibleId,
    this.message,
  });

  final String id;
  final String titre;
  final String rubrique;
  final String? message;
  final DateTime echeance;
  final OrigineRappel origine;
  final CibleRappel cible;
  final int cibleId;

  /// Nombre de jours restants (négatif si l'échéance est dépassée).
  int joursRestants([DateTime? maintenant]) =>
      ech.joursRestants(echeance, maintenant: maintenant);

  /// Vrai si la date d'échéance est déjà passée.
  bool estDepassee([DateTime? maintenant]) => joursRestants(maintenant) < 0;

  /// Libellé du délai (« Échéance dans 3 j », « Échéance dépassée »...).
  String libelleDelai([DateTime? maintenant]) =>
      ech.libelleDelai(echeance, maintenant: maintenant);

  /// Date d'échéance au format `JJ/MM/AAAA`.
  String get echeanceTexte => ech.formatDateCourte(echeance);
}
