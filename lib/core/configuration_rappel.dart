/// Configuration des rappels de délais, commune à toutes les rubriques
/// comportant une durée (permission, mission, service, parcours...).
library;

import '../core/echeances.dart' as echeances;

/// Mode de déclenchement d'un rappel.
enum ModeRappel {
  /// Le rappel est affiché chaque jour jusqu'à l'échéance (et tant qu'il n'a
  /// pas été exploité).
  chaqueJour,

  /// Le rappel n'apparaît qu'à partir de [ConfigurationRappel.joursAvant]
  /// jours avant l'échéance.
  joursAvant,
}

/// Préférences de rappel enregistrées dans `app_preference`.
const String cleModeRappel = 'notification_rappel_mode';
const String cleJoursAvantRappel = 'notification_rappel_jours_avant';

/// Valeurs par défaut : rappel quotidien, 7 jours avant en mode daté.
class ConfigurationRappel {
  const ConfigurationRappel({
    this.mode = ModeRappel.chaqueJour,
    this.joursAvant = 7,
  });

  final ModeRappel mode;
  final int joursAvant;

  ConfigurationRappel copyWith({ModeRappel? mode, int? joursAvant}) =>
      ConfigurationRappel(
        mode: mode ?? this.mode,
        joursAvant: joursAvant ?? this.joursAvant,
      );

  /// Vrai si un rappel dont l'échéance est [echeance] doit être affiché.
  ///
  /// Les échéances dépassées restent affichées dans les deux modes tant que
  /// l'utilisateur ne les a pas marquées « exploité ».
  bool doitAfficher(DateTime echeance, {DateTime? maintenant}) {
    if (mode == ModeRappel.chaqueJour) return true;
    final jours = echeances.joursRestants(echeance, maintenant: maintenant);
    return jours <= joursAvant;
  }

  ///Lecture des préférences (clés absentes ou invalides => valeurs par défaut).
  static ConfigurationRappel depuisPreferences(Map<String, String> valeurs) {
    final brut = (valeurs[cleJoursAvantRappel] ?? '').trim();
    final jours = int.tryParse(brut);
    return ConfigurationRappel(
      mode: valeurs[cleModeRappel] == 'jours_avant'
          ? ModeRappel.joursAvant
          : ModeRappel.chaqueJour,
      joursAvant:
          jours == null || jours < 0 ? 7 : (jours > 365 ? 365 : jours),
    );
  }
}
