import 'package:flutter/material.dart';

import '../core/configuration_rappel.dart';
import '../data/database.dart';

/// Preferences de l'utilisateur (personnalisation de l'application).
class Preferences {
  const Preferences({
    this.themeMode = ThemeMode.light,
    this.masquageDonneesConfidentielles = false,
    this.configurationRappel = const ConfigurationRappel(),
  });

  final ThemeMode themeMode;
  final bool masquageDonneesConfidentielles;
  final ConfigurationRappel configurationRappel;

  Preferences copyWith({
    ThemeMode? themeMode,
    bool? masquageDonneesConfidentielles,
    ConfigurationRappel? configurationRappel,
  }) {
    return Preferences(
      themeMode: themeMode ?? this.themeMode,
      masquageDonneesConfidentielles:
          masquageDonneesConfidentielles ?? this.masquageDonneesConfidentielles,
      configurationRappel: configurationRappel ?? this.configurationRappel,
    );
  }
}

/// Etat de personnalisation de l'application (theme, confidentialite, ...).
class PreferencesProvider extends ChangeNotifier {
  final AppDatabase _db;
  Preferences _preferences = const Preferences();

  PreferencesProvider({AppDatabase? db}) : _db = db ?? AppDatabase.instance;

  bool _charge = true;

  /// Vrai tant que les preferences n'ont pas ete chargees.
  bool get chargement => _charge;

  Preferences get preferences => _preferences;

  ThemeMode get themeMode => _preferences.themeMode;

  bool get masquageDonneesConfidentielles =>
      _preferences.masquageDonneesConfidentielles;

  ModeRappel get modeRappel => _preferences.configurationRappel.mode;

  int get joursAvantRappel => _preferences.configurationRappel.joursAvant;

  ConfigurationRappel get configurationRappel =>
      _preferences.configurationRappel;

  Future<void> charger() async {
    try {
      final rows = await _db.listerPreferences();
      _preferences = Preferences(
        themeMode: rows['theme'] == 'dark' ? ThemeMode.dark : ThemeMode.light,
        masquageDonneesConfidentielles: rows['confidentialite'] == '1',
        configurationRappel: ConfigurationRappel.depuisPreferences(rows),
      );
    } catch (e) {
      debugPrint('PreferencesProvider.charger : $e');
    } finally {
      _charge = false;
      notifyListeners();
    }
  }

  Future<void> sauvegarderTheme(ThemeMode themeMode) async {
    _preferences = _preferences.copyWith(themeMode: themeMode);
    await _db.sauvegarderPreference(
        'theme', themeMode == ThemeMode.dark ? 'dark' : 'light');
    notifyListeners();
  }

  Future<void> sauvegarderMasquage(bool masquage) async {
    _preferences = _preferences.copyWith(
        masquageDonneesConfidentielles: masquage);
    await _db.sauvegarderPreference(
        'confidentialite', masquage ? '1' : '0');
    notifyListeners();
  }

  /// Enregistre le mode de rappel et, le cas echeant, le nombre de jours
  /// avant l'echeance a partir duquel les rappels sont affiches.
  Future<void> sauvegarderRappel({
    ModeRappel? mode,
    int? joursAvant,
  }) async {
    final config = _preferences.configurationRappel.copyWith(
      mode: mode,
      joursAvant: joursAvant,
    );
    _preferences = _preferences.copyWith(configurationRappel: config);
    await _db.sauvegarderPreference(
      cleModeRappel,
      config.mode == ModeRappel.joursAvant ? 'jours_avant' : 'chaque_jour',
    );
    await _db.sauvegarderPreference(
      cleJoursAvantRappel,
      '${config.joursAvant}',
    );
    notifyListeners();
  }

  /// Remet les preferences a leurs valeurs par defaut.
  Future<void> reinitialiser() async {
    _preferences = const Preferences();
    await _db.sauvegarderPreference('theme', 'light');
    await _db.sauvegarderPreference('confidentialite', '0');
    await _db.sauvegarderPreference(cleModeRappel, 'chaque_jour');
    await _db.sauvegarderPreference(cleJoursAvantRappel, '7');
    notifyListeners();
  }
}
