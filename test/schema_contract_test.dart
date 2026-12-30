import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_fitness/data/app_database.dart';

/// Hält das aktuelle Schema fest. Ändert es sich, schlägt der Test fehl,
/// bis Migration, Migrationstest und Fixture angepasst sind (siehe
/// CLAUDE.md): `UPDATE_SCHEMA=1 flutter test test/schema_contract_test.dart`
const _fixture = 'test/schema/current.sql';

Future<String> currentSchema() async {
  final db = AppDatabase(NativeDatabase.memory());
  final rows = await db
      .customSelect(
        'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL ORDER BY type DESC, name',
      )
      .get();
  await db.close();
  return [
    '-- schemaVersion ${db.schemaVersion}',
    for (final r in rows) '${r.read<String>('sql').trim()};',
  ].join('\n---\n');
}

void main() {
  test('schema fixture matches the app schema', () async {
    final schema = await currentSchema();
    if (Platform.environment['UPDATE_SCHEMA'] == '1') {
      File(_fixture)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('$schema\n');
    }
    expect(File(_fixture).readAsStringSync().trim(), schema.trim());
  });

  test('v1-Schema (ältestes veröffentlichtes) öffnet und behält Daten', () async {
    // Vorlage für künftige Migrationstests: echtes v1-Schema mit Bestandsdaten.
    final db = AppDatabase(NativeDatabase.memory(setup: (raw) {
      final sql = File('test/migrations/v1.sql').readAsStringSync();
      for (final statement in sql.split('---')) {
        final body = statement
            .split('\n')
            .where((l) => !l.startsWith('--'))
            .join('\n')
            .trim();
        if (body.isNotEmpty) raw.execute(body);
      }
      raw.execute(
        'INSERT INTO routines (id, name, sort_order, archived, created_at) '
        "VALUES ('r1', 'Ganzkörper A', 0, 0, 0)",
      );
      raw.execute('PRAGMA user_version = 1');
    }));
    addTearDown(db.close);
    final routines = await db.select(db.routines).get();
    expect(routines.single.name, 'Ganzkörper A');
  });

  test('v1 → v2: Bestandsdaten landen im eigenen Profil', () async {
    final db = AppDatabase(NativeDatabase.memory(setup: (raw) {
      final sql = File('test/migrations/v1.sql').readAsStringSync();
      for (final statement in sql.split('---')) {
        final body = statement
            .split('\n')
            .where((l) => !l.startsWith('--'))
            .join('\n')
            .trim();
        if (body.isNotEmpty) raw.execute(body);
      }
      raw.execute(
        'INSERT INTO routines (id, name, sort_order, archived, created_at) '
        "VALUES ('r1', 'Ganzkörper A', 0, 0, 0)",
      );
      raw.execute(
        'INSERT INTO workouts (id, routine_id, name, started_at, finished_at) '
        "VALUES ('w1', 'r1', 'Ganzkörper A', 100, 200)",
      );
      raw.execute(
        'INSERT INTO unlocked_achievements (id, unlocked_at, seen) '
        "VALUES ('first_workout', 200, 1)",
      );
      raw.execute(
        'INSERT INTO personal_records (id, exercise_id, workout_id, value, achieved_at) '
        "VALUES ('pr1', 'squat', 'w1', 50, 200)",
      );
      raw.execute('PRAGMA user_version = 1');
    }));
    addTearDown(db.close);
    final self = (await db.select(db.profiles).get()).single.id;
    expect(await db.activeProfileId(), self);
    expect((await db.select(db.routines).getSingle()).profileId, self);
    expect((await db.select(db.workouts).getSingle()).profileId, self);
    expect((await db.select(db.personalRecords).getSingle()).profileId, self);
    final a = await db.select(db.unlockedAchievements).getSingle();
    expect(a.achievementId, 'first_workout');
    expect(a.profileId, self);
    // Neue Änderungen werden ab jetzt für den Abgleich vorgemerkt.
    await db.customStatement("UPDATE routines SET name = 'B' WHERE id = 'r1'");
    expect(
      (await db.select(db.hubMeta).get()).map((m) => m.key),
      contains('r1'),
    );
  });
}
