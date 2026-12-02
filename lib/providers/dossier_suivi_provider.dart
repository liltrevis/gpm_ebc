import 'package:flutter/foundation.dart';

import '../data/dossier_suivi_repository.dart';
import '../models/dossier_suivi.dart';

/// Etat du dossier de suivi d'un militaire : parcours, punitions, medical,
/// notations et historique agrege.
class DossierSuiviProvider extends ChangeNotifier {
  final DossierSuiviRepository _repo;
  DossierSuiviProvider(this._repo);

  int? militaireId;
  bool loading = false;

  List<DossierParcours> parcours = [];
  List<DossierPunition> punitions = [];
  List<DossierMedical> medical = [];
  List<DossierNotation> notations = [];
  List<EvenementDossier> historique = [];

  /// Dotation individuelle (arme individuelle et tenues).
  DossierDotation? dotation;

  /// Derniere notation connue (maniere habituelle de servir).
  DossierNotation? get derniereNotation =>
      notations.isEmpty ? null : notations.first;

  /// Charge l'ensemble du dossier du militaire [id].
  Future<void> charger(int id) async {
    militaireId = id;
    loading = true;
    notifyListeners();
    try {
      parcours = await _repo.parcours(id);
      punitions = await _repo.punitions(id);
      medical = await _repo.medical(id);
      notations = await _repo.notations(id);
      dotation = await _repo.dotation(id);
      historique = await _repo.historique(id);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> enregistrerParcours(
    DossierParcours entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.enregistrerParcours(entree,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> supprimerParcours(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.supprimerParcours(id,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> enregistrerPunition(
    DossierPunition entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.enregistrerPunition(entree,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> supprimerPunition(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.supprimerPunition(id,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> enregistrerMedical(
    DossierMedical entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.enregistrerMedical(entree,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> supprimerMedical(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.supprimerMedical(id,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> enregistrerNotation(
    DossierNotation entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.enregistrerNotation(entree,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> supprimerNotation(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.supprimerNotation(id,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> enregistrerDotation(
    DossierDotation entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.enregistrerDotation(entree,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> supprimerDotation(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    await _repo.supprimerDotation(id,
        utilisateurId: utilisateurId, utilisateurNom: utilisateurNom);
    await _recharger();
  }

  Future<void> _recharger() async {
    final id = militaireId;
    if (id != null) await charger(id);
  }
}
