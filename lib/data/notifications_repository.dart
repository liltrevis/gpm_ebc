import 'package:sqflite/sqflite.dart';

import '../core/configuration_rappel.dart';
import '../core/echeances.dart';
import '../core/format.dart';
import '../core/positions.dart';
import '../models/dossier_suivi.dart';
import '../models/rappel_delai.dart';

/// Construit les rappels de délais à partir des données réellement saisies
/// dans l'application :
/// - positions des effectifs (début + durée et/ou fin explicite) ;
/// - services (date de fin) ;
/// - parcours du dossier de suivi (mission, stage, activité, qualification).
///
/// Le mode de rappel (chaque jour / N jours avant) est lu dans les préférences
/// de l'application et s'applique à toutes les rubriques.
class NotificationsRepository {
  NotificationsRepository(this.db);

  final Database db;

  /// Lit la configuration des rappels enregistrée dans `app_preference`.
  /// Retourne les valeurs par défaut si la table ou les clés sont absentes.
  Future<ConfigurationRappel> _configurationRappel() async {
    if (!await _tableExiste('app_preference')) {
      return const ConfigurationRappel();
    }
    final rows = await db.query('app_preference');
    final valeurs = <String, String>{
      for (final r in rows)
        (r['cle'] as String? ?? ''): (r['valeur'] as String? ?? ''),
    };
    return ConfigurationRappel.depuisPreferences(valeurs);
  }

  Future<bool> _tableExiste(String nom) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name = ?",
      [nom],
    );
    return rows.isNotEmpty;
  }

  /// Tous les rappels de délais, triés du plus urgent au moins urgent.
  Future<List<RappelDelai>> rappelsDelais({
    int? sectionId,
    int? createurId,
    DateTime? dateReference,
  }) async {
    final maintenant = dateSeule(dateReference ?? DateTime.now());
    final configuration = await _configurationRappel();
    final rappels = <RappelDelai>[];

    if (await _tableExiste('personnel')) {
      rappels.addAll(await _rappelsPositions(
        maintenant: maintenant,
        sectionId: sectionId,
        configuration: configuration,
      ));
    }
    if (await _tableExiste('service')) {
      rappels.addAll(await _rappelsServices(
        maintenant: maintenant,
        sectionId: sectionId,
        createurId: createurId,
        configuration: configuration,
      ));
    }
    if (await _tableExiste('dossier_parcours')) {
      rappels.addAll(await _rappelsParcours(
        maintenant: maintenant,
        sectionId: sectionId,
        configuration: configuration,
      ));
    }

    rappels.sort((a, b) {
      final parDate = a.echeance.compareTo(b.echeance);
      return parDate != 0 ? parDate : a.titre.compareTo(b.titre);
    });
    return rappels;
  }

  Future<List<RappelDelai>> _rappelsPositions({
    required DateTime maintenant,
    int? sectionId,
    required ConfigurationRappel configuration,
  }) async {
    final where = <String>[
      'p.actif = 1',
      "p.position_debut IS NOT NULL AND TRIM(p.position_debut) <> ''",
      "((p.position_duree IS NOT NULL AND TRIM(p.position_duree) <> '') "
          "OR (p.position_fin IS NOT NULL AND TRIM(p.position_fin) <> ''))",
    ];
    final args = <Object?>[];
    if (sectionId != null) {
      where.add('p.id IN (SELECT ao.militaire_id FROM affectation_organique ao '
          'WHERE ao.actif = 1 AND ao.section_id = ?)');
      args.add(sectionId);
    }
    final rows = await db.rawQuery('''
SELECT p.id AS militaire_id, p.nom_prenoms, p.matricule,
       p.position, p.position_precision, p.position_debut, p.position_fin,
       p.position_duree, g.code AS grade_code
FROM personnel p
LEFT JOIN grade g ON g.id = p.grade_id
WHERE ${where.join(' AND ')}
''', args);

    final rappels = <RappelDelai>[];
    for (final r in rows) {
      final debut = r['position_debut'] as String?;
      final duree = r['position_duree'] as String?;
      final finTexte = (r['position_fin'] as String? ?? '').trim();
      final fin = parserDate(finTexte);
      // La date de fin explicite de la période prime sur la durée libre.
      final echeance = fin ?? calculerEcheance(debut, duree);
      if (echeance == null) continue;
      if (!configuration.doitAfficher(echeance, maintenant: maintenant)) {
        continue;
      }

      final militaireId = (r['militaire_id'] as int?) ?? 0;
      final nom = (r['nom_prenoms'] as String? ?? '').trim();
      final grade = (r['grade_code'] as String? ?? '').trim();
      final nomAffiche =
          [grade, nom].where((e) => e.isNotEmpty).join(' ').trim();
      final position = libellePosition(
        r['position'] as String?,
        r['position_precision'] as String?,
      );
      final dureeTexte = (duree ?? '').trim();
      final morceaux = <String>[
        if (position.isNotEmpty) position,
        'depuis le ${formatDateFr(debut)}',
        if (fin != null) 'fin le ${formatDateFr(fin.toIso8601String())}',
        if (dureeTexte.isNotEmpty) 'durée : $dureeTexte',
      ];
      final id = fin != null
          ? 'position|$militaireId|${debut?.trim()}|fin:$finTexte|$dureeTexte'
          : 'position|$militaireId|${debut?.trim()}|$dureeTexte';

      rappels.add(RappelDelai(
        id: id,
        titre: nomAffiche.isEmpty ? 'Militaire #$militaireId' : nomAffiche,
        message: morceaux.join(' · '),
        rubrique: 'Effectifs',
        echeance: echeance,
        origine: OrigineRappel.position,
        cible: CibleRappel.personnel,
        cibleId: militaireId,
      ));
    }
    return rappels;
  }

  Future<List<RappelDelai>> _rappelsServices({
    required DateTime maintenant,
    int? sectionId,
    int? createurId,
    required ConfigurationRappel configuration,
  }) async {
    final where = <String>[
      "sv.date_fin IS NOT NULL AND TRIM(sv.date_fin) <> ''",
      "(sv.statut IS NULL OR sv.statut <> 'ANNULE')",
    ];
    final args = <Object?>[];
    if (sectionId != null) {
      final filtreSection = await _tableExiste('service_affectation') &&
          await _tableExiste('affectation_organique');
      if (filtreSection) {
        where.add('(sv.id IN ('
            'SELECT DISTINCT sa.service_id FROM service_affectation sa '
            'JOIN personnel p ON p.id = sa.militaire_id '
            'JOIN affectation_organique ao '
            'ON ao.militaire_id = p.id AND ao.actif = 1 '
            'WHERE ao.section_id = ?'
            ') OR sv.created_by = ?)');
        args.add(sectionId);
        args.add(createurId);
      }
    }

    final rows = await db.rawQuery('''
SELECT sv.id, sv.date, sv.creneau_debut, sv.creneau_fin, sv.date_fin,
       sv.libelle, sv.statut, ts.libelle AS type_libelle
FROM service sv
LEFT JOIN type_service ts ON ts.id = sv.type_service_id
WHERE ${where.join(' AND ')}
''', args);

    final rappels = <RappelDelai>[];
    for (final r in rows) {
      final echeance = parserDate(r['date_fin'] as String?);
      if (echeance == null) continue;
      if (!configuration.doitAfficher(echeance, maintenant: maintenant)) {
        continue;
      }

      final id = (r['id'] as int?) ?? 0;
      final libelle = (r['libelle'] as String? ?? '').trim();
      final type = (r['type_libelle'] as String? ?? '').trim();
      final titre = libelle.isNotEmpty
          ? libelle
          : (type.isNotEmpty ? type : 'Service');

      final dateService = parserDate(r['date'] as String?);
      final creneau = [
        (r['creneau_debut'] as String? ?? '').trim(),
        (r['creneau_fin'] as String? ?? '').trim(),
      ].where((e) => e.isNotEmpty).join('-');
      final morceaux = <String>[
        if (dateService != null)
          'Service du ${formatDateFr(dateService.toIso8601String())}',
        if (creneau.isNotEmpty) creneau,
      ];

      rappels.add(RappelDelai(
        id: 'service|$id|${r['date_fin']}',
        titre: titre,
        message: morceaux.isEmpty ? null : morceaux.join(' · '),
        rubrique: 'Services',
        echeance: echeance,
        origine: OrigineRappel.service,
        cible: CibleRappel.service,
        cibleId: id,
      ));
    }
    return rappels;
  }

  Future<List<RappelDelai>> _rappelsParcours({
    required DateTime maintenant,
    int? sectionId,
    required ConfigurationRappel configuration,
  }) async {
    final where = <String>[
      'p.actif = 1',
      "((dp.date IS NOT NULL AND TRIM(dp.date) <> '') "
          "OR (dp.date_fin IS NOT NULL AND TRIM(dp.date_fin) <> ''))",
      "((dp.duree IS NOT NULL AND TRIM(dp.duree) <> '') "
          "OR (dp.date_fin IS NOT NULL AND TRIM(dp.date_fin) <> ''))",
    ];
    final args = <Object?>[];
    if (sectionId != null) {
      where.add('dp.militaire_id IN (SELECT ao.militaire_id '
          'FROM affectation_organique ao '
          'WHERE ao.actif = 1 AND ao.section_id = ?)');
      args.add(sectionId);
    }
    final rows = await db.rawQuery('''
SELECT dp.id, dp.militaire_id, dp.date, dp.date_fin, dp.type, dp.libelle,
       dp.duree, p.nom_prenoms, g.code AS grade_code
FROM dossier_parcours dp
JOIN personnel p ON p.id = dp.militaire_id AND p.actif = 1
LEFT JOIN grade g ON g.id = p.grade_id
WHERE ${where.join(' AND ')}
''', args);

    final rappels = <RappelDelai>[];
    for (final r in rows) {
      final dateDebut = r['date'] as String?;
      final duree = r['duree'] as String?;
      final finTexte = (r['date_fin'] as String? ?? '').trim();
      final fin = parserDate(finTexte);
      // La date de fin explicite de la période prime sur la durée libre.
      final echeance = fin ?? calculerEcheance(dateDebut, duree);
      if (echeance == null) continue;
      if (!configuration.doitAfficher(echeance, maintenant: maintenant)) {
        continue;
      }

      final id = (r['id'] as int?) ?? 0;
      final militaireId = (r['militaire_id'] as int?) ?? 0;
      final nom = (r['nom_prenoms'] as String? ?? '').trim();
      final grade = (r['grade_code'] as String? ?? '').trim();
      final nomAffiche =
          [grade, nom].where((e) => e.isNotEmpty).join(' ').trim();
      final type = typeParcoursDepuis(r['type'] as String?);
      final typeLibelle = kTypesParcours[type] ?? 'Parcours';
      final libelle = (r['libelle'] as String? ?? '').trim();
      final dureeTexte = (duree ?? '').trim();
      final idRappel = fin != null
          ? 'parcours|$id|${dateDebut?.trim()}|fin:$finTexte|$dureeTexte'
          : 'parcours|$id|${dateDebut?.trim()}|$dureeTexte';

      rappels.add(RappelDelai(
        id: idRappel,
        titre: '$typeLibelle : ${libelle.isEmpty ? 'sans libellé' : libelle}',
        message: [
          if (nomAffiche.isNotEmpty) nomAffiche,
          if ((dateDebut ?? '').trim().isNotEmpty)
            'depuis le ${formatDateFr(dateDebut)}',
          if (fin != null) 'fin le ${formatDateFr(fin.toIso8601String())}',
          if (dureeTexte.isNotEmpty) 'durée : $dureeTexte',
        ].join(' · '),
        rubrique: typeLibelle,
        echeance: echeance,
        origine: OrigineRappel.parcours,
        cible: CibleRappel.personnel,
        cibleId: militaireId,
      ));
    }
    return rappels;
  }
}
