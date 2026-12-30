import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/exercises/exercise.dart';
import 'connection/connection.dart';

part 'app_database.g.dart';

// Alle Enums werden als Index gespeichert (`intEnum`): neue Werte nur hinten
// anhängen, nie umsortieren oder löschen.

/// Einstellungen als Schlüssel/Wert (tolerant lesen, siehe SettingsKeys).
class LocalSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Eigene Übungen. Eingebaute stehen im Code (`builtinExercises`).
class CustomExercises extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get equipment => intEnum<Equipment>()();
  IntColumn get tracking => intEnum<Tracking>()();
  IntColumn get primaryMuscle => intEnum<Muscle>()();
  TextColumn get notes => text().nullable()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Trainingsplan („Ganzkörper A“). Pläne werden reihum trainiert.
class Routines extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  /// Profil, dem der Plan gehört (v2).
  TextColumn get profileId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Übung in einem Plan, mit Ziel (Sätze, Wiederholungsbereich, Pause).
class RoutineExercises extends Table {
  TextColumn get id => text()();
  TextColumn get routineId => text()();
  TextColumn get exerciseId => text()();
  IntColumn get position => integer().withDefault(const Constant(0))();
  IntColumn get sets => integer().withDefault(const Constant(3))();
  IntColumn get repMin => integer().withDefault(const Constant(8))();
  IntColumn get repMax => integer().withDefault(const Constant(12))();

  /// Haltezeit je Satz (Sekunden) bzw. Dauer (Minuten × 60) bei Ausdauer.
  IntColumn get targetSeconds => integer().nullable()();
  IntColumn get restSeconds => integer().withDefault(const Constant(90))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Ein Training. Läuft, solange `finishedAt` leer ist (überlebt das
/// Schließen der App).
class Workouts extends Table {
  TextColumn get id => text()();
  TextColumn get routineId => text().nullable()();
  TextColumn get name => text()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get finishedAt => dateTime().nullable()();
  TextColumn get note => text().nullable()();

  /// Profil, das trainiert hat (v2).
  TextColumn get profileId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Ein Satz in einem Training. Vorgeschlagene Werte stehen schon vor dem
/// Abhaken drin; gezählt wird nur `done`.
class WorkoutSets extends Table {
  TextColumn get id => text()();
  TextColumn get workoutId => text()();
  TextColumn get exerciseId => text()();

  /// Reihenfolge der Übung im Training.
  IntColumn get exerciseOrder => integer()();
  IntColumn get setIndex => integer()();
  RealColumn get weightKg => real().nullable()();
  IntColumn get reps => integer().nullable()();

  /// Haltezeit bzw. Ausdauer-Dauer in Sekunden.
  IntColumn get seconds => integer().nullable()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// Ziel aus dem Plan zum Zeitpunkt des Trainings (für die Progression).
  IntColumn get repMin => integer().nullable()();
  IntColumn get repMax => integer().nullable()();
  IntColumn get restSeconds => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Freigeschaltete Erfolge je Profil.
///
/// `id` ist ab v2 `<profil>:<erfolg>`; ältere Zeilen tragen nur die
/// Erfolgs-ID – maßgeblich ist daher [achievementId].
class UnlockedAchievements extends Table {
  TextColumn get id => text()();

  /// ID aus `Achievements.all` (v2).
  TextColumn get achievementId => text().nullable()();
  TextColumn get profileId => text().nullable()();
  DateTimeColumn get unlockedAt => dateTime()();

  /// In der App schon gezeigt (Hinweis „neu“).
  BoolColumn get seen => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Persönliche Rekorde (für Erfolge und „Neuer Rekord!“-Hinweise).
class PersonalRecords extends Table {
  TextColumn get id => text()();
  TextColumn get exerciseId => text()();
  TextColumn get workoutId => text()();

  /// Leistungswert (siehe `Stats.performance`).
  RealColumn get value => real()();
  RealColumn get previous => real().nullable()();
  DateTimeColumn get achievedAt => dateTime()();
  TextColumn get profileId => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Person, für die trainiert wird (v2). Spiegelt die Sammlung `profile`
/// des gemeinsamen Hub-Bereichs (Protokoll § 9); ohne Server rein lokal.
class Profiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// Kürzel für Avatare (z. B. „MA“); leer = aus dem Namen.
  TextColumn get short => text().withDefault(const Constant(''))();

  /// Farbe als „#RRGGBB“ (leer = automatisch).
  TextColumn get color => text().withDefault(const Constant(''))();

  /// `adult` | `child` | `pet`.
  TextColumn get kind => text().withDefault(const Constant('adult'))();
  IntColumn get birthYear => integer().nullable()();

  /// Konto des Hubs, wenn das Profil eine Person mit eigenem Konto ist.
  TextColumn get userId => text().nullable()();

  /// JSON-Liste der Konten, die ein verwaltetes Profil bearbeiten dürfen.
  TextColumn get managedBy => text().withDefault(const Constant('[]'))();

  /// Unbekannte Felder anderer Apps (JSON) – unverändert weitergeben.
  TextColumn get extra => text().withDefault(const Constant('{}'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Sync-Stand je geteilter Zeile (v2), gepflegt von SQL-Triggern.
///
/// Statt `hub_*`-Spalten in jeder Tabelle (CLIENT-GUIDE § 5) hält diese
/// Tabelle hlc/rev/dirty/node/deleted je (Sammlung, Schlüssel). Gelöschte
/// Zeilen bleiben hier als Grabstein stehen. Für Sammlungen ohne eigene
/// Tabelle (z. B. `family`, `diet`) liegt der Inhalt in [data].
class HubMeta extends Table {
  TextColumn get collection => text()();
  TextColumn get key => text()();
  IntColumn get hlc => integer().withDefault(const Constant(0))();
  IntColumn get rev => integer().withDefault(const Constant(0))();
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  /// Gerät der letzten Änderung; leer = dieses Gerät.
  TextColumn get node => text().withDefault(const Constant(''))();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  TextColumn get data => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {collection, key};
}

/// Anmeldestand und Sync-Zustand des Hubs (v2). Wird nie gesichert oder
/// wiederhergestellt (enthält die geheimen Schlüssel dieses Geräts).
class HubKv extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    LocalSettings,
    CustomExercises,
    Routines,
    RoutineExercises,
    Workouts,
    WorkoutSets,
    UnlockedAchievements,
    PersonalRecords,
    Profiles,
    HubMeta,
    HubKv,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? openAppDatabase());

  @override
  int get schemaVersion => 2;

  /// Tabellen, die mit dem Hub abgeglichen werden (Sammlung = Tabellenname;
  /// nie umbenennen). Alle haben einen Text-Primärschlüssel `id`.
  static const syncTables = [
    'profiles',
    'custom_exercises',
    'routines',
    'routine_exercises',
    'workouts',
    'workout_sets',
    'personal_records',
    'unlocked_achievements',
  ];

  /// Tabellen mit Profil-Zuordnung.
  static const profileTables = [
    'routines',
    'workouts',
    'personal_records',
    'unlocked_achievements',
  ];

  static const _uuid = Uuid();

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
      await _createHubTriggers();
    },
    // Schritte strikt aufsteigend: jeder Block bringt v(n-1) → v(n).
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        // Profile und Hub-Sync.
        await m.addColumn(routines, routines.profileId);
        await m.addColumn(workouts, workouts.profileId);
        await m.addColumn(personalRecords, personalRecords.profileId);
        await m.addColumn(
          unlockedAchievements,
          unlockedAchievements.achievementId,
        );
        await m.addColumn(unlockedAchievements, unlockedAchievements.profileId);
        await customStatement(
          'UPDATE unlocked_achievements SET achievement_id = id',
        );
        await m.createTable(profiles);
        await m.createTable(hubMeta);
        await m.createTable(hubKv);
        await _createIndexes();
        await _createHubTriggers();
      }
    },
    beforeOpen: (details) async {
      await ensureProfile();
    },
  );

  /// Sorgt für mindestens ein Profil („Ich“) und ordnet Zeilen ohne Profil
  /// (alte Daten, alte Sicherungen) dem eigenen Profil zu.
  Future<void> ensureProfile() async {
    Future<String?> read(String key) async {
      final rows = await customSelect(
        'SELECT value FROM local_settings WHERE key = ?',
        variables: [Variable.withString(key)],
      ).get();
      return rows.isEmpty ? null : rows.first.read<String>('value');
    }

    Future<void> write(String key, String value) => customStatement(
      'INSERT INTO local_settings (key, value) VALUES (?, ?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      [key, value],
    );

    final ids = [
      for (final r in await customSelect('SELECT id FROM profiles').get())
        r.read<String>('id'),
    ];
    final stored = await read(ProfileKeys.self);
    var self = stored;
    if (ids.isEmpty) {
      self = _uuid.v4();
      await customStatement(
        'INSERT INTO profiles (id, name) VALUES (?, ?)',
        [self, ''],
      );
      ids.add(self);
    }
    if (self == null || !ids.contains(self)) self = ids.first;
    if (self != stored) await write(ProfileKeys.self, self);
    final active = await read(ProfileKeys.active);
    if (active == null || !ids.contains(active)) {
      await write(ProfileKeys.active, self);
    }
    for (final t in profileTables) {
      await customStatement(
        'UPDATE "$t" SET profile_id = ? WHERE profile_id IS NULL',
        [self],
      );
    }
  }

  /// Aktives Profil (für neue Zeilen).
  Future<String> activeProfileId() async {
    final rows = await customSelect(
      'SELECT value FROM local_settings WHERE key = ?',
      variables: [Variable.withString(ProfileKeys.active)],
      readsFrom: {localSettings},
    ).get();
    return rows.first.read<String>('value');
  }

  /// SQL-Ausdruck für das aktive Profil (Streams aktualisieren sich beim
  /// Wechsel, weil `local_settings` mitgelesen wird).
  Expression<String> get activeProfile => subqueryExpression<String>(
    selectOnly(localSettings)
      ..addColumns([localSettings.value])
      ..where(localSettings.key.equals(ProfileKeys.active)),
  );

  /// Gleiches als SQL-Text für `customSelect`.
  static const activeProfileSql =
      "(SELECT value FROM local_settings WHERE key = '${ProfileKeys.active}')";

  /// Hybride Uhr in SQL: max(jetzt_ms << 16, größter bekannter Wert + 1).
  static const _hlcSql =
      "MAX(((CAST(strftime('%s','now') AS INTEGER) * 1000 + "
      "CAST(substr(strftime('%f','now'), 4) AS INTEGER)) << 16), "
      '(SELECT COALESCE(MAX(hlc), 0) FROM hub_meta) + 1)';

  /// Jede lokale Änderung an geteilten Tabellen markiert die Zeile als
  /// ausstehend – ohne dass jede Schreibstelle daran denken muss. Beim
  /// Übernehmen fremder Stände überschreibt der Sync danach den Eintrag.
  Future<void> _createHubTriggers() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_hub_meta_dirty ON hub_meta (dirty, collection)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_hub_meta_hlc ON hub_meta (hlc)',
    );
    for (final t in syncTables) {
      for (final op in ['INSERT', 'UPDATE']) {
        await customStatement(
          'CREATE TRIGGER IF NOT EXISTS hub_${op == 'INSERT' ? 'ins' : 'upd'}_$t '
          'AFTER $op ON "$t" BEGIN '
          'INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) '
          "VALUES ('$t', NEW.id, $_hlcSql, 0, 1, '', 0) "
          'ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, '
          "dirty = 1, node = '', deleted = 0; "
          'END',
        );
      }
      await customStatement(
        'CREATE TRIGGER IF NOT EXISTS hub_del_$t AFTER DELETE ON "$t" BEGIN '
        'INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted) '
        "VALUES ('$t', OLD.id, $_hlcSql, 0, 1, '', 1) "
        'ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, '
        "dirty = 1, node = '', deleted = 1; "
        // Nie hochgeladen: kein Grabstein nötig.
        "DELETE FROM hub_meta WHERE collection = '$t' AND key = OLD.id AND rev = 0; "
        'END',
      );
    }
  }

  Future<void> _createIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_workout_sets_workout '
      'ON workout_sets (workout_id, exercise_order, set_index)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_workout_sets_exercise '
      'ON workout_sets (exercise_id, done)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_workouts_started '
      'ON workouts (started_at)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_routine_exercises_routine '
      'ON routine_exercises (routine_id, position)',
    );
    if (await _hasColumn('workouts', 'profile_id')) {
      await customStatement(
        'CREATE INDEX IF NOT EXISTS idx_workouts_profile '
        'ON workouts (profile_id, started_at)',
      );
    }
  }

  Future<bool> _hasColumn(String table, String column) async {
    final rows = await customSelect('PRAGMA table_info("$table")').get();
    return rows.any((r) => r.read<String>('name') == column);
  }
}

/// Schlüssel der Profil-Einstellungen (in `local_settings`).
abstract final class ProfileKeys {
  /// Eigenes Profil dieses Nutzers.
  static const self = 'self_profile';

  /// Gerade gewähltes Profil („Für wen?“).
  static const active = 'active_profile';
}
