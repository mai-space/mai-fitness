import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';

/// Profile („Für wen?“): wer trainiert. Pläne, Trainings, Rekorde und
/// Erfolge gehören je zu einem Profil; eigene Übungen teilen sich alle.
class ProfileRepository {
  ProfileRepository(this.db);

  final AppDatabase db;
  static const _uuid = Uuid();

  /// Alle Profile, das eigene zuerst.
  Stream<List<Profile>> watchAll() {
    final self = _setting(ProfileKeys.self);
    return (db.select(db.profiles)..orderBy([(p) => OrderingTerm(expression: p.name)]))
        .watch()
        .asyncMap((rows) async {
      final id = await self;
      return [
        ...rows.where((p) => p.id == id),
        ...rows.where((p) => p.id != id),
      ];
    });
  }

  Future<List<Profile>> all() => watchAll().first;

  /// Aktives Profil (wechselt mit der Auswahl).
  Stream<Profile?> watchActive() =>
      (db.select(db.profiles)..where((p) => p.id.equalsExp(db.activeProfile)))
          .watchSingleOrNull();

  Future<Profile?> active() =>
      (db.select(db.profiles)..where((p) => p.id.equalsExp(db.activeProfile)))
          .getSingleOrNull();

  Future<String?> selfId() => _setting(ProfileKeys.self);

  Future<String?> _setting(String key) async {
    final row = await (db.select(
      db.localSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> setActive(String id) => db
      .into(db.localSettings)
      .insertOnConflictUpdate(LocalSetting(key: ProfileKeys.active, value: id));

  /// Anlegen ([id] leer) oder ändern; liefert die ID.
  Future<String> save({
    String? id,
    required String name,
    String kind = 'adult',
    int? birthYear,
    String color = '',
  }) async {
    final pid = id ?? _uuid.v4();
    if (id == null) {
      await db.into(db.profiles).insert(
        ProfilesCompanion.insert(
          id: pid,
          name: name.trim(),
          kind: Value(kind),
          birthYear: Value(birthYear),
          color: Value(color),
        ),
      );
    } else {
      await (db.update(db.profiles)..where((p) => p.id.equals(pid))).write(
        ProfilesCompanion(
          name: Value(name.trim()),
          kind: Value(kind),
          birthYear: Value(birthYear),
          color: Value(color),
        ),
      );
    }
    return pid;
  }

  /// Profil samt seiner Trainings, Pläne, Rekorde und Erfolge löschen.
  /// Das eigene Profil lässt sich nicht löschen.
  Future<bool> delete(String id) async {
    if (id == await selfId()) return false;
    await db.transaction(() async {
      if (await _setting(ProfileKeys.active) == id) {
        await setActive((await selfId())!);
      }
      await db.customStatement(
        'DELETE FROM workout_sets WHERE workout_id IN '
        '(SELECT id FROM workouts WHERE profile_id = ?)',
        [id],
      );
      await db.customStatement(
        'DELETE FROM routine_exercises WHERE routine_id IN '
        '(SELECT id FROM routines WHERE profile_id = ?)',
        [id],
      );
      for (final t in AppDatabase.profileTables) {
        await db.customStatement('DELETE FROM "$t" WHERE profile_id = ?', [id]);
      }
      await (db.delete(db.profiles)..where((p) => p.id.equals(id))).go();
    });
    return true;
  }
}

/// Kürzel für den Avatar: „Max Mustermann“ → „MM“, „Lea“ → „L“.
String profileInitials(Profile p, String fallbackName) {
  if (p.short.trim().isNotEmpty) return p.short.trim();
  final name = p.name.trim().isEmpty ? fallbackName : p.name.trim();
  final parts = name.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  String first(String s) => String.fromCharCode(s.runes.first).toUpperCase();
  if (parts.length == 1) return first(parts.first);
  return first(parts.first) + first(parts.last);
}
