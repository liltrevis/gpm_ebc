import 'package:sqflite/sqflite.dart';

import '../models/dossier_suivi.dart';
import 'journal.dart';

/// Depot du dossier de suivi du personnel (parcours, punitions, medical,
/// notations) et de l'historique agrege.
class DossierSuiviRepository {
  final Database db;
  DossierSuiviRepository(this.db);

  static const Map<String, String> _codesMedical = {
    'MALADE': 'MALADE',
    'REPOS_MEDICAL': 'REPOS_MEDICAL',
  };

  static const Map<String, String> _codesPermission = {
    'EN_PERMISSION': 'EN_PERMISSION',
    'EN_CONGE': 'EN_CONGE',
  };

  // ---------------------------------------------------------------------------
  // Parcours (missions, stages, qualifications, activites)
  // ---------------------------------------------------------------------------
  Future<List<DossierParcours>> parcours(int militaireId) async {
    final rows = await db.query(
      'dossier_parcours',
      where: 'militaire_id = ?',
      whereArgs: [militaireId],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(DossierParcours.fromMap).toList();
  }

  Future<int> enregistrerParcours(
    DossierParcours entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    final map = entree.toMap();
    final id = await _enregistrer(
      table: 'dossier_parcours',
      id: entree.id,
      valeurs: map,
      utilisateurId: utilisateurId,
      utilisateurNom: utilisateurNom,
    );
    return id;
  }

  Future<void> supprimerParcours(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _supprimer('dossier_parcours', id, utilisateurId, utilisateurNom);

  // ---------------------------------------------------------------------------
  // Punitions
  // ---------------------------------------------------------------------------
  Future<List<DossierPunition>> punitions(int militaireId) async {
    final rows = await db.query(
      'dossier_punition',
      where: 'militaire_id = ?',
      whereArgs: [militaireId],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(DossierPunition.fromMap).toList();
  }

  Future<int> enregistrerPunition(
    DossierPunition entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _enregistrer(
        table: 'dossier_punition',
        id: entree.id,
        valeurs: entree.toMap(),
        utilisateurId: utilisateurId,
        utilisateurNom: utilisateurNom,
      );

  Future<void> supprimerPunition(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _supprimer('dossier_punition', id, utilisateurId, utilisateurNom);

  // ---------------------------------------------------------------------------
  // Medical
  // ---------------------------------------------------------------------------
  Future<List<DossierMedical>> medical(int militaireId) async {
    final rows = await db.query(
      'dossier_medical',
      where: 'militaire_id = ?',
      whereArgs: [militaireId],
      orderBy: 'date DESC, id DESC',
    );
    return rows.map(DossierMedical.fromMap).toList();
  }

  Future<int> enregistrerMedical(
    DossierMedical entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _enregistrer(
        table: 'dossier_medical',
        id: entree.id,
        valeurs: entree.toMap(),
        utilisateurId: utilisateurId,
        utilisateurNom: utilisateurNom,
      );

  Future<void> supprimerMedical(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _supprimer('dossier_medical', id, utilisateurId, utilisateurNom);

  // ---------------------------------------------------------------------------
  // Notations mensuelles (/20)
  // ---------------------------------------------------------------------------
  Future<List<DossierNotation>> notations(int militaireId) async {
    final rows = await db.query(
      'dossier_notation',
      where: 'militaire_id = ?',
      whereArgs: [militaireId],
      orderBy: 'periode DESC, id DESC',
    );
    return rows.map(DossierNotation.fromMap).toList();
  }

  Future<int> enregistrerNotation(
    DossierNotation entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _enregistrer(
        table: 'dossier_notation',
        id: entree.id,
        valeurs: entree.toMap(),
        utilisateurId: utilisateurId,
        utilisateurNom: utilisateurNom,
      );

  Future<void> supprimerNotation(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _supprimer('dossier_notation', id, utilisateurId, utilisateurNom);

  // ---------------------------------------------------------------------------
  // Dotation (arme individuelle et tenues possedees)
  // ---------------------------------------------------------------------------
  Future<DossierDotation?> dotation(int militaireId) async {
    final rows = await db.query(
      'dossier_dotation',
      where: 'militaire_id = ?',
      whereArgs: [militaireId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DossierDotation.fromMap(rows.first);
  }

  Future<int> enregistrerDotation(
    DossierDotation entree, {
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    var id = entree.id;
    if (id == null) {
      final existantes = await db.query(
        'dossier_dotation',
        columns: ['id'],
        where: 'militaire_id = ?',
        whereArgs: [entree.militaireId],
        limit: 1,
      );
      if (existantes.isNotEmpty) id = existantes.first['id'] as int?;
    }
    return _enregistrer(
      table: 'dossier_dotation',
      id: id,
      valeurs: entree.toMap(),
      utilisateurId: utilisateurId,
      utilisateurNom: utilisateurNom,
    );
  }

  Future<void> supprimerDotation(
    int id, {
    int? utilisateurId,
    String? utilisateurNom,
  }) =>
      _supprimer('dossier_dotation', id, utilisateurId, utilisateurNom);

  // ---------------------------------------------------------------------------
  // Historique agrege
  // ---------------------------------------------------------------------------

  /// Historique complet : entrees du dossier + permissions/maladies issues de
  /// la table `situation`, du plus recent au plus ancien.
  Future<List<EvenementDossier>> historique(int militaireId) async {
    final entreesParcours = await parcours(militaireId);
    final entreesPunitions = await punitions(militaireId);
    final entreesMedical = await medical(militaireId);
    final entreesNotations = await notations(militaireId);
    final situations = await _situations(militaireId);
    return fusionnerHistorique(
      parcours: entreesParcours,
      punitions: entreesPunitions,
      medical: entreesMedical,
      notations: entreesNotations,
      situations: situations,
    );
  }

  Future<List<EvenementDossier>> _situations(int militaireId) async {
    final rows = await db.rawQuery('''
SELECT s.date_debut, s.motif, s.lieu, st.code AS code, st.libelle AS libelle
FROM situation s
JOIN statut st ON st.id = s.statut_id
WHERE s.militaire_id = ?
ORDER BY s.date_debut DESC, s.id DESC
''', [militaireId]);
    final evenements = <EvenementDossier>[];
    for (final r in rows) {
      final code = r['code'] as String?;
      CategorieEvenement? categorie;
      if (_codesMedical.containsKey(code)) {
        categorie = CategorieEvenement.medical;
      } else if (_codesPermission.containsKey(code)) {
        categorie = CategorieEvenement.permission;
      }
      if (categorie == null) continue;
      final date = (r['date_debut'] as String?)?.split('T').first;
      final details = [r['motif'], r['lieu']]
          .map((v) => (v ?? '').toString().trim())
          .where((v) => v.isNotEmpty)
          .join(' · ');
      evenements.add(EvenementDossier(
        date: date,
        categorie: categorie,
        titre: (r['libelle'] ?? 'Situation').toString(),
        detail: details.isEmpty ? null : details,
      ));
    }
    return evenements;
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------
  Future<int> _enregistrer({
    required String table,
    required int? id,
    required Map<String, Object?> valeurs,
    int? utilisateurId,
    String? utilisateurNom,
  }) async {
    final now = DateTime.now().toIso8601String();
    final map = Map<String, Object?>.from(valeurs);
    int resultat;
    if (id == null) {
      map['created_at'] = now;
      map['created_by'] = utilisateurId;
      resultat = await db.insert(table, map);
    } else {
      resultat = id;
      await db.update(table, map, where: 'id = ?', whereArgs: [id]);
    }
    await Journal.tracer(
      db,
      action: id == null ? 'CREATE' : 'UPDATE',
      entite: table,
      entiteId: '$resultat',
      utilisateurId: utilisateurId,
      utilisateurNom: utilisateurNom,
      apres: map,
    );
    await Journal.enfiler(
      db,
      entite: table,
      entiteId: '$resultat',
      action: id == null ? 'CREATE' : 'UPDATE',
      payload: map,
    );
    return resultat;
  }

  Future<void> _supprimer(
    String table,
    int id,
    int? utilisateurId,
    String? utilisateurNom,
  ) async {
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
    await Journal.tracer(
      db,
      action: 'DELETE',
      entite: table,
      entiteId: '$id',
      utilisateurId: utilisateurId,
      utilisateurNom: utilisateurNom,
    );
    await Journal.enfiler(
      db,
      entite: table,
      entiteId: '$id',
      action: 'DELETE',
    );
  }
}
