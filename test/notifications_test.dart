import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpm_ebc/core/configuration_rappel.dart';
import 'package:gpm_ebc/core/echeances.dart';
import 'package:gpm_ebc/data/notifications_repository.dart';
import 'package:gpm_ebc/models/rappel_delai.dart';
import 'package:gpm_ebc/providers/notifications_provider.dart';
import 'package:gpm_ebc/widgets/notifications_panel.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Date au format `yyyy-MM-dd` decalee de [jours] par rapport a aujourd'hui.
String _jour(int jours) {
  final d = DateTime.now().add(Duration(days: jours));
  final mois = d.month.toString().padLeft(2, '0');
  final jour = d.day.toString().padLeft(2, '0');
  return '${d.year}-$mois-$jour';
}

Future<Database> _base() async {
  sqfliteFfiInit();
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  await db.execute('CREATE TABLE grade(id INTEGER PRIMARY KEY, code TEXT)');
  await db.execute('''
CREATE TABLE personnel(
  id INTEGER PRIMARY KEY, nom_prenoms TEXT, matricule TEXT, grade_id INTEGER,
  actif INTEGER, position TEXT, position_precision TEXT,
  position_debut TEXT, position_fin TEXT, position_duree TEXT)
''');
  await db.execute('''
CREATE TABLE affectation_organique(
  id INTEGER PRIMARY KEY, militaire_id INTEGER, section_id INTEGER, actif INTEGER)
''');
  await db.execute(
      'CREATE TABLE type_service(id INTEGER PRIMARY KEY, libelle TEXT)');
  await db.execute('''
CREATE TABLE service(
  id INTEGER PRIMARY KEY, date TEXT, creneau_debut TEXT, creneau_fin TEXT,
  type_service_id INTEGER, libelle TEXT, statut TEXT, created_by INTEGER,
  date_fin TEXT)
''');
  await db.execute(
      'CREATE TABLE service_affectation(id INTEGER PRIMARY KEY, service_id INTEGER, militaire_id INTEGER)');
  await db.execute('''
CREATE TABLE dossier_parcours(
  id INTEGER PRIMARY KEY, militaire_id INTEGER, type TEXT, libelle TEXT,
  date TEXT, date_fin TEXT, duree TEXT)
''');
  await db.execute('''
CREATE TABLE app_preference(
  id INTEGER PRIMARY KEY, cle TEXT NOT NULL UNIQUE, valeur TEXT, maj_le TEXT)
''');
  // Par défaut, les tests se placent en mode « 30 jours avant » afin de
  // conserver les échéances récentes sans être inondés par l'historique.
  await db.insert('app_preference', {
    'cle': 'notification_rappel_mode',
    'valeur': 'jours_avant',
  });
  await db.insert('app_preference', {
    'cle': 'notification_rappel_jours_avant',
    'valeur': '30',
  });
  await db.insert('grade', {'id': 1, 'code': 'SGT'});
  await db.insert('personnel', {
    'id': 1,
    'nom_prenoms': 'ALPHA',
    'grade_id': 1,
    'actif': 1,
    'position': 'Permission',
    'position_precision': 'COURTE DUREE',
    'position_debut': _jour(-2),
    'position_duree': '3 jours',
  });
  await db.insert('personnel', {
    'id': 2,
    'nom_prenoms': 'BRAVO',
    'grade_id': 1,
    'actif': 1,
    'position': 'Mission',
    'position_debut': _jour(-2),
    'position_duree': '2 semaines',
  });
  await db.insert('affectation_organique',
      {'id': 1, 'militaire_id': 1, 'section_id': 1, 'actif': 1});
  await db.insert('affectation_organique',
      {'id': 2, 'militaire_id': 2, 'section_id': 2, 'actif': 1});
  await db.insert('type_service', {'id': 1, 'libelle': 'Garde'});
  await db.insert('service', {
    'id': 10,
    'date': _jour(-1),
    'creneau_debut': '06:00',
    'creneau_fin': '18:00',
    'type_service_id': 1,
    'statut': 'VALIDE',
    'created_by': 1,
    'date_fin': _jour(1),
  });
  await db.insert('service', {
    'id': 11,
    'date': _jour(-1),
    'type_service_id': 1,
    'statut': 'ANNULE',
    'date_fin': _jour(1),
  });
  await db.insert('service', {
    'id': 12,
    'date': _jour(-40),
    'type_service_id': 1,
    'statut': 'VALIDE',
    'date_fin': _jour(-40),
  });
  await db.insert('dossier_parcours', {
    'id': 20,
    'militaire_id': 1,
    'type': 'MISSION',
    'libelle': 'LOMO NORD',
    'date': _jour(-10),
    'duree': '15 jours',
  });
  await db.insert('dossier_parcours', {
    'id': 21,
    'militaire_id': 1,
    'type': 'STAGE',
    'libelle': 'ANCIEN',
    'date': _jour(-200),
    'duree': '1 mois',
  });
  return db;
}

class _FakeStore implements ExploitesStore {
  _FakeStore([Set<String>? initial]) : ids = {...?initial};

  Set<String> ids;

  @override
  Future<Set<String>> charger() async => {...ids};

  @override
  Future<void> sauvegarder(Set<String> valeurs) async {
    ids = {...valeurs};
  }
}

void main() {
  test('les durees libres sont converties en echeance', () {
    final debut = DateTime(2026, 1, 10);
    expect(ajouterDuree(debut, '48h'), DateTime(2026, 1, 12));
    expect(ajouterDuree(debut, '3 jours'), DateTime(2026, 1, 13));
    expect(ajouterDuree(debut, '2 semaines'), DateTime(2026, 1, 24));
    expect(ajouterDuree(debut, '1 mois'), DateTime(2026, 2, 10));
    expect(ajouterDuree(debut, '90 minutes'), DateTime(2026, 1, 10, 1, 30));
    expect(ajouterDuree(debut, 'bonjour'), isNull);
  });

  test('le mode de rappel filtre selon le nombre de jours avant', () {
    final echeance = DateTime(2026, 1, 20);
    final reference = DateTime(2026, 1, 10);
    const quotidien = ConfigurationRappel(mode: ModeRappel.chaqueJour);
    const cinqJours = ConfigurationRappel(
      mode: ModeRappel.joursAvant,
      joursAvant: 5,
    );
    expect(quotidien.doitAfficher(echeance, maintenant: reference), isTrue);
    expect(cinqJours.doitAfficher(echeance, maintenant: reference), isFalse);
    expect(
      cinqJours.doitAfficher(DateTime(2026, 1, 15), maintenant: reference),
      isTrue,
    );
    // Une échéance dépassée reste affichée dans les deux modes.
    expect(
      cinqJours.doitAfficher(DateTime(2026, 1, 1), maintenant: reference),
      isTrue,
    );
  });

  test('la date de fin explicite prime sur la durée libre', () async {
    final db = await _base();
    await db.insert('personnel', {
      'id': 3,
      'nom_prenoms': 'CHARLIE',
      'grade_id': 1,
      'actif': 1,
      'position': 'Mission',
      'position_debut': _jour(-100),
      'position_duree': '3 jours',
      'position_fin': _jour(2),
    });
    await db.insert('dossier_parcours', {
      'id': 22,
      'militaire_id': 1,
      'type': 'ACTIVITE',
      'libelle': 'PERIODE EXPLICITE',
      'date': _jour(-100),
      'duree': '1 jour',
      'date_fin': _jour(3),
    });

    final rappels = await NotificationsRepository(db)
        .rappelsDelais(dateReference: DateTime.now());
    final position = rappels.firstWhere((r) => r.id.startsWith('position|3|'));
    expect(dateSeule(position.echeance), dateSeule(DateTime.now().add(
      const Duration(days: 2),
    )));
    expect(position.message, contains('fin le'));
    expect(position.id, contains('fin:${_jour(2)}'));

    final parcours =
        rappels.firstWhere((r) => r.id.startsWith('parcours|22|'));
    expect(dateSeule(parcours.echeance), dateSeule(DateTime.now().add(
      const Duration(days: 3),
    )));
    expect(parcours.message, contains('fin le'));

    await db.close();
  });

  test('le mode chaque jour conserve les échéances anciennes', () async {
    final db = await _base();
    await db.update(
      'app_preference',
      {'valeur': 'chaque_jour'},
      where: 'cle = ?',
      whereArgs: ['notification_rappel_mode'],
    );

    final rappels = await NotificationsRepository(db)
        .rappelsDelais(dateReference: DateTime.now());
    final ids = rappels.map((r) => r.id).toList();

    // Toutes les positions, services et parcours non annulés sont affichés,
    // y compris ceux dont l'échéance est largement dépassée.
    expect(ids.where((id) => id.startsWith('position|')).length, 2);
    expect(ids, contains('service|10|${_jour(1)}'));
    expect(ids, contains('service|12|${_jour(-40)}'));
    expect(ids, contains('parcours|20|${_jour(-10)}|15 jours'));
    expect(ids, contains('parcours|21|${_jour(-200)}|1 mois'));
    // Un service annulé reste exclu.
    expect(ids.any((id) => id.startsWith('service|11|')), isFalse);

    await db.close();
  });

  test('le mode N jours masque les échéances encore lointaines', () async {
    final db = await _base();
    await db.update(
      'app_preference',
      {'valeur': '5'},
      where: 'cle = ?',
      whereArgs: ['notification_rappel_jours_avant'],
    );
    await db.insert('service', {
      'id': 13,
      'date': _jour(8),
      'type_service_id': 1,
      'statut': 'VALIDE',
      'date_fin': _jour(10),
    });

    final rappels = await NotificationsRepository(db)
        .rappelsDelais(dateReference: DateTime.now());
    final ids = rappels.map((r) => r.id).toList();

    // Position 1 échoit dans 1 jour, position 2 dans 12 jours.
    expect(ids.any((id) => id.startsWith('position|1|')), isTrue);
    expect(ids.any((id) => id.startsWith('position|2|')), isFalse);
    // Service à 10 jours masqué, mais échéances dépassées conservées.
    expect(ids.any((id) => id.startsWith('service|13|')), isFalse);
    expect(ids, contains('service|12|${_jour(-40)}'));

    await db.close();
  });

  test('les rappels proviennent des positions, services et parcours', () async {
    final db = await _base();
    final rappels =
        await NotificationsRepository(db).rappelsDelais(dateReference: DateTime.now());
    final ids = rappels.map((r) => r.id).toList();

    expect(ids.where((id) => id.startsWith('position|')).length, 2);
    expect(ids, contains('service|10|${_jour(1)}'));
    expect(ids, contains('parcours|20|${_jour(-10)}|15 jours'));
    // Les échéances dépassées restent affichées tant qu'elles ne sont pas
    // marquées « exploité » ; un service annulé reste exclu.
    expect(ids, contains('service|12|${_jour(-40)}'));
    expect(ids, contains('parcours|21|${_jour(-200)}|1 mois'));
    expect(ids.any((id) => id.startsWith('service|11|')), isFalse);

    final position = rappels.firstWhere((r) => r.id.startsWith('position|1|'));
    expect(position.cible, CibleRappel.personnel);
    expect(position.cibleId, 1);
    expect(position.rubrique, 'Effectifs');

    final service = rappels.firstWhere((r) => r.id.startsWith('service|10|'));
    expect(service.cible, CibleRappel.service);
    expect(service.cibleId, 10);
    expect(service.titre, 'Garde');

    final parcours =
        rappels.firstWhere((r) => r.id.startsWith('parcours|20|'));
    expect(parcours.cible, CibleRappel.personnel);
    expect(parcours.titre, 'Mission : LOMO NORD');
    await db.close();
  });

  test('le perimetre restreint les rappels au peloton', () async {
    final db = await _base();
    final rappels = await NotificationsRepository(db)
        .rappelsDelais(sectionId: 1, createurId: 1);
    expect(rappels.every((r) => r.cibleId != 2), isTrue);
    expect(rappels.any((r) => r.id == 'position|1|${_jour(-2)}|3 jours'), isTrue);
    expect(rappels.any((r) => r.id == 'position|2|${_jour(-2)}|2 semaines'),
        isFalse);
    await db.close();
  });

  test('le provider memorise les rappels exploites', () async {
    final db = await _base();
    final store = _FakeStore();
    final provider = NotificationsProvider(db, store: store);
    await provider.charger();

    expect(provider.rappels, isNotEmpty);
    expect(provider.nonExploites, provider.rappels.length);

    final premier = provider.rappels.first;
    await provider.marquerExploite(premier.id);
    expect(provider.estExploite(premier.id), isTrue);
    expect(store.ids, contains(premier.id));
    expect(provider.nonExploites, provider.rappels.length - 1);

    await provider.marquerToutExploite();
    expect(provider.nonExploites, 0);
    expect(store.ids.length, provider.rappels.length);
    await db.close();
  });

  testWidgets('le panneau affiche les etats non exploite et exploite',
      (tester) async {
    final rappel = RappelDelai(
      id: 'position|1|2026-01-01|3 jours',
      titre: 'SGT ALPHA',
      rubrique: 'Effectifs',
      echeance: DateTime.now().add(const Duration(days: 2)),
      origine: OrigineRappel.position,
      cible: CibleRappel.personnel,
      cibleId: 1,
    );

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NotificationsPanel(
          reminders: [rappel],
          exploites: const {},
        ),
      ),
    ));
    expect(find.text('Non exploité'), findsOneWidget);
    expect(find.text('1 non exploité'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NotificationsPanel(
          reminders: [rappel],
          exploites: {rappel.id},
        ),
      ),
    ));
    expect(find.text('Exploité'), findsOneWidget);
    expect(find.text('Non exploité'), findsNothing);
    expect(find.textContaining('non exploité'), findsNothing);
  });
}
