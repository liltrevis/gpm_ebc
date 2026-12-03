import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../data/database.dart';
import '../data/notifications_repository.dart';
import '../models/rappel_delai.dart';

/// Stockage de l'état « exploité » des rappels (clé = identifiant stable).
abstract class ExploitesStore {
  Future<Set<String>> charger();
  Future<void> sauvegarder(Set<String> ids);
}

/// Stockage persistant dans la table `app_preference`.
class PreferencesExploitesStore implements ExploitesStore {
  PreferencesExploitesStore({AppDatabase? db})
      : _db = db ?? AppDatabase.instance;

  static const String cle = 'notifications_exploitees';

  final AppDatabase _db;

  @override
  Future<Set<String>> charger() async {
    final preferences = await _db.listerPreferences();
    final brut = (preferences[cle] ?? '').trim();
    if (brut.isEmpty) return <String>{};
    try {
      final decode = jsonDecode(brut);
      if (decode is List) {
        return decode.whereType<String>().toSet();
      }
    } catch (_) {
      // Valeur illisible : on repart d'un état vide.
    }
    return <String>{};
  }

  @override
  Future<void> sauvegarder(Set<String> ids) async {
    final liste = ids.toList()..sort();
    await _db.sauvegarderPreference(cle, jsonEncode(liste));
  }
}

/// Centralise les rappels de délais de toutes les rubriques de l'application.
///
/// Un seul bloc de notifications est affiché sur le tableau de bord. Chaque
/// rappel possède un identifiant stable et un état « exploité » persistant.
class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider(Database db, {ExploitesStore? store})
      : _db = db,
        _store = store ?? PreferencesExploitesStore();

  final Database _db;
  final ExploitesStore _store;

  List<RappelDelai> _rappels = const [];
  Set<String> _exploites = <String>{};
  bool _chargement = false;
  int? _sectionId;
  int? _createurId;

  List<RappelDelai> get rappels => List.unmodifiable(_rappels);
  Set<String> get exploites => Set.unmodifiable(_exploites);
  bool get chargement => _chargement;

  /// Nombre de rappels qui n'ont pas encore été exploités.
  int get nonExploites =>
      _rappels.where((r) => !_exploites.contains(r.id)).length;

  bool estExploite(String id) => _exploites.contains(id);

  /// Recharge les rappels et l'état « exploité » depuis la base.
  Future<void> charger({int? sectionId, int? createurId}) async {
    _sectionId = sectionId;
    _createurId = createurId;
    _chargement = true;
    notifyListeners();
    var succes = false;
    try {
      final rappels = await NotificationsRepository(_db).rappelsDelais(
        sectionId: sectionId,
        createurId: createurId,
      );
      final exploites = await _store.charger();
      final ids = rappels.map((r) => r.id).toSet();
      final conserves = exploites.where(ids.contains).toSet();
      if (conserves.length != exploites.length) {
        await _store.sauvegarder(conserves);
      }
      _rappels = rappels;
      _exploites = conserves;
      succes = true;
    } catch (e) {
      debugPrint('NotificationsProvider.charger : $e');
      if (!succes) _rappels = const [];
    } finally {
      _chargement = false;
      notifyListeners();
    }
  }

  /// Recharge avec le dernier périmètre connu (après une navigation).
  Future<void> rafraichir() =>
      charger(sectionId: _sectionId, createurId: _createurId);

  /// Marque un rappel comme exploité (persistant).
  Future<void> marquerExploite(String id) async {
    if (_exploites.contains(id)) return;
    _exploites = {..._exploites, id};
    notifyListeners();
    try {
      await _store.sauvegarder(_exploites);
    } catch (e) {
      debugPrint('NotificationsProvider.marquerExploite : $e');
    }
  }

  /// Marque tous les rappels affichés comme exploités.
  Future<void> marquerToutExploite() async {
    final ids = _rappels.map((r) => r.id).toSet();
    if (ids.difference(_exploites).isEmpty) return;
    _exploites = {..._exploites, ...ids};
    notifyListeners();
    try {
      await _store.sauvegarder(_exploites);
    } catch (e) {
      debugPrint('NotificationsProvider.marquerToutExploite : $e');
    }
  }
}
