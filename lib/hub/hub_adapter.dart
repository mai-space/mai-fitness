import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:mai_hub_client/mai_hub_client.dart';

import '../data/app_database.dart';

/// Wohin eine Sammlung gehört (Space-IDs aus `hub_kv`).
class HubSpaces {
  const HubSpaces({this.fitness, this.profiles});

  /// Persönlicher Space der App `fitness` (alle eigenen Geräte).
  final String? fitness;

  /// `hub`-Space für Profile: Familie, sonst persönlich.
  final String? profiles;

  String? of(String collection) =>
      HubAdapter.hubCollections.contains(collection) ? profiles : fitness;
}

/// Brücke zwischen [HubSync] und der drift-Datenbank.
///
/// Den Sync-Stand je Zeile pflegen SQL-Trigger in `hub_meta` (siehe
/// `AppDatabase._createHubTriggers`). `d` ist die Zeile mit ihren
/// SQL-Spaltennamen (Zeiten in Sekunden, wie drift sie speichert) plus
/// `profile` als Verweis nach Protokoll § 9.
class HubAdapter implements HubSyncAdapter {
  HubAdapter(this.db, {required this.spaces, required this.userId});

  final AppDatabase db;
  HubSpaces spaces;

  /// Eigenes Konto – für das Zusammenführen des eigenen Profils.
  String userId;

  /// Sammlungen des gemeinsamen `hub`-Bereichs. Nur `profile` hat eine
  /// eigene Tabelle; die übrigen liegen als JSON in `hub_meta.data`.
  static const hubCollections = {'profile', 'family', 'diet', 'pref'};

  /// Höchstens so viele Änderungen je Hochladen (Server: `limits.batch`).
  static const batch = 400;

  /// Sammlung → lokale Tabelle.
  static String? tableOf(String collection) => switch (collection) {
    'profile' => 'profiles',
    'family' || 'diet' || 'pref' => null,
    _ when AppDatabase.syncTables.contains(collection) => collection,
    _ => null,
  };

  /// Lokale Tabelle → Sammlung (Profile heißen im Hub `profile`).
  static String collectionOf(String table) =>
      table == 'profiles' ? 'profile' : table;

  TableInfo<Table, dynamic> _table(String name) =>
      db.allTables.firstWhere((t) => t.actualTableName == name);

  /// Schlüssel in `hub_meta`: Tabellenname (Trigger) bzw. Sammlung.
  static String _metaCollection(String collection) =>
      tableOf(collection) ?? collection;

  List<String> _collectionsFor(String spaceId) => [
    for (final t in AppDatabase.syncTables)
      if (spaces.of(collectionOf(t)) == spaceId) t,
    for (final c in hubCollections)
      if (tableOf(c) == null && spaces.profiles == spaceId) c,
  ];

  // --- Abhol-Stand ---

  @override
  Future<int> cursor(String spaceId) async =>
      int.tryParse(await _kv('cursor:$spaceId') ?? '') ?? 0;

  @override
  Future<void> saveCursor(String spaceId, int cursor) =>
      _setKv('cursor:$spaceId', '$cursor');

  Future<String?> _kv(String key) async {
    final row = await (db.select(
      db.hubKv,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setKv(String key, String value) =>
      db.into(db.hubKv).insertOnConflictUpdate(HubKvData(key: key, value: value));

  // --- Hochladen ---

  @override
  Future<List<LocalRecord>> pending(String spaceId) async {
    final cols = _collectionsFor(spaceId);
    if (cols.isEmpty) return const [];
    final metas = await (db.select(db.hubMeta)
          ..where((m) => m.dirty.equals(true) & m.collection.isIn(cols))
          ..orderBy([(m) => OrderingTerm(expression: m.hlc)])
          ..limit(batch))
        .get();
    final out = <LocalRecord>[];
    for (final m in metas) {
      final collection = collectionOf(m.collection);
      if (m.deleted) {
        out.add(LocalRecord(collection: collection, key: m.key, hlc: m.hlc, baseRev: m.rev, deleted: true));
        continue;
      }
      final Map<String, dynamic>? data;
      if (tableOf(collection) == null) {
        data = m.data == null ? null : (jsonDecode(m.data!) as Map).cast<String, dynamic>();
      } else {
        data = await _rowData(m.collection, m.key);
      }
      if (data == null) continue;
      out.add(LocalRecord(collection: collection, key: m.key, hlc: m.hlc, baseRev: m.rev, data: data));
    }
    return out;
  }

  Future<Map<String, dynamic>?> _rowData(String table, String id) async {
    final rows = await db
        .customSelect('SELECT * FROM "$table" WHERE id = ?', variables: [Variable.withString(id)])
        .get();
    if (rows.isEmpty) return null;
    final row = Map<String, dynamic>.of(rows.first.data)..remove('id');
    if (table == 'profiles') return _profileOut(row);
    if (row['profile_id'] != null) row['profile'] = row['profile_id'];
    return row;
  }

  /// Profil im Format von Protokoll § 9.
  static Map<String, dynamic> _profileOut(Map<String, dynamic> row) {
    final extra = _decodeMap(row['extra'] as String?);
    return {
      ...extra,
      'name': row['name'],
      'short': row['short'],
      'color': row['color'],
      'kind': row['kind'],
      'birth_year': row['birth_year'],
      'user_id': row['user_id'],
      'managed_by': _decodeList(row['managed_by'] as String?),
    };
  }

  static Map<String, dynamic> _decodeMap(String? s) {
    try {
      return (jsonDecode(s ?? '{}') as Map).cast<String, dynamic>();
    } catch (_) {
      return {};
    }
  }

  static List<String> _decodeList(String? s) {
    try {
      return (jsonDecode(s ?? '[]') as List).whereType<String>().toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<LocalVersion?> localVersion(String spaceId, String collection, String key) async {
    final m = await _meta(_metaCollection(collection), key);
    if (m == null) return null;
    return LocalVersion(m.hlc, m.node.isEmpty ? _deviceId : m.node);
  }

  /// Gerät dieses Kontos (für Gleichstände); setzt der Dienst.
  String _deviceId = '';
  set deviceId(String v) => _deviceId = v;

  Future<HubMetaData?> _meta(String collection, String key) =>
      (db.select(db.hubMeta)..where((m) => m.collection.equals(collection) & m.key.equals(key)))
          .getSingleOrNull();

  @override
  Future<void> markPushed(String spaceId, String collection, String key, int rev, int hlc) =>
      db.customStatement(
        'UPDATE hub_meta SET rev = ?, dirty = CASE WHEN hlc = ? THEN 0 ELSE dirty END '
        'WHERE collection = ? AND key = ?',
        [rev, hlc, _metaCollection(collection), key],
      );

  // --- Übernehmen ---

  @override
  Future<void> applyRemote(String spaceId, RemoteRecord r, {required bool apply}) async {
    final metaCol = _metaCollection(r.collection);
    // Revision nur für den Space merken, in den die Sammlung gehört (Profile
    // können noch im persönlichen hub-Space liegen).
    final ownSpace = spaces.of(r.collection) == spaceId;
    final known = tableOf(r.collection) != null || hubCollections.contains(r.collection);
    if (!known) return; // fremde Sammlung (neuere App-Version) – ignorieren
    await db.transaction(() async {
      if (!apply) {
        if (ownSpace) {
          await db.customStatement(
            'UPDATE hub_meta SET rev = ? WHERE collection = ? AND key = ?',
            [r.rev, metaCol, r.key],
          );
        }
        return;
      }
      final table = tableOf(r.collection);
      String? data;
      if (table == null) {
        data = r.deleted ? null : jsonEncode(r.data);
      } else if (r.deleted) {
        await db.customStatement('DELETE FROM "$table" WHERE id = ?', [r.key]);
      } else {
        await _upsert(table, r.key, table == 'profiles' ? _profileIn(r.data) : r.data);
      }
      final old = await _meta(metaCol, r.key);
      await db.customStatement(
        'INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted, data) '
        'VALUES (?, ?, ?, ?, 0, ?, ?, ?) '
        'ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, '
        'rev = excluded.rev, dirty = 0, node = excluded.node, '
        'deleted = excluded.deleted, data = excluded.data',
        [
          metaCol, r.key, r.hlc,
          ownSpace ? r.rev : (old?.rev ?? 0),
          r.node.isEmpty ? '-' : r.node,
          r.deleted ? 1 : 0, data,
        ],
      );
      if (table == 'profiles' && !r.deleted) await _mergeOwnProfile(r);
    });
    final t = tableOf(r.collection);
    if (t != null) db.markTablesUpdated({_table(t)});
  }

  /// Fremde Daten schreiben: nur bekannte Spalten, fehlende behalten ihren
  /// Wert bzw. Standard (verschiedene App-Versionen).
  Future<void> _upsert(String table, String id, Map<String, dynamic> data) async {
    final info = _table(table);
    final cols = {for (final c in info.$columns) c.name};
    final values = <String, Object?>{
      for (final e in data.entries)
        if (cols.contains(e.key) && e.key != 'id') e.key: _sqlValue(e.value),
    };
    if (table != 'profiles' && !values.containsKey('profile_id') && data['profile'] is String) {
      if (cols.contains('profile_id')) values['profile_id'] = data['profile'];
    }
    final names = ['id', ...values.keys];
    final quoted = names.map((n) => '"$n"').join(', ');
    final marks = List.filled(names.length, '?').join(', ');
    final update = values.keys.isEmpty
        ? 'NOTHING'
        : 'UPDATE SET ${values.keys.map((n) => '"$n" = excluded."$n"').join(', ')}';
    try {
      await db.customStatement(
        'INSERT INTO "$table" ($quoted) VALUES ($marks) ON CONFLICT(id) DO $update',
        [id, ...values.values],
      );
    } on Object {
      // Unvollständiger Datensatz (Pflichtfeld fehlt): überspringen statt
      // den ganzen Sync anzuhalten.
    }
  }

  static Object? _sqlValue(Object? v) => switch (v) {
    bool b => b ? 1 : 0,
    Map() || List() => jsonEncode(v),
    _ => v,
  };

  /// Profil aus dem Hub-Format in Spalten.
  static Map<String, dynamic> _profileIn(Map<String, dynamic> d) {
    const known = {'name', 'short', 'color', 'kind', 'birth_year', 'user_id', 'managed_by'};
    return {
      'name': d['name'] is String ? d['name'] : '',
      if (d['short'] is String) 'short': d['short'],
      if (d['color'] is String) 'color': d['color'],
      if (d['kind'] is String) 'kind': d['kind'],
      'birth_year': d['birth_year'] is int ? d['birth_year'] : null,
      'user_id': d['user_id'] is String ? d['user_id'] : null,
      'managed_by': jsonEncode(d['managed_by'] is List ? (d['managed_by'] as List).whereType<String>().toList() : const []),
      'extra': jsonEncode({
        for (final e in d.entries)
          if (!known.contains(e.key)) e.key: e.value,
      }),
    };
  }

  /// Ein anderes Gerät desselben Kontos hat schon „mein“ Profil angelegt:
  /// lokales eigenes Profil darauf umschreiben (CLIENT-GUIDE § 4). Ein neu
  /// verbundenes Gerät (eigenes Profil nie hochgeladen) übernimmt immer das
  /// vorhandene; sonst gewinnt die kleinere ID, damit zwei Geräte sich nicht
  /// gegenseitig umschreiben.
  Future<void> _mergeOwnProfile(RemoteRecord r) async {
    if (userId.isEmpty || r.data['user_id'] != userId) return;
    final self = await _setting(ProfileKeys.self);
    if (self == null || self == r.key) return;
    final mine = await _meta('profiles', self);
    final uploaded = mine != null && mine.rev > 0;
    if (uploaded && r.key.compareTo(self) > 0) return;
    await remapProfile(db, from: self, to: r.key);
  }

  Future<String?> _setting(String key) async {
    final row = await (db.select(
      db.localSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }
}

/// Alle Daten von Profil [from] auf [to] umhängen und [from] löschen.
Future<void> remapProfile(AppDatabase db, {required String from, required String to}) =>
    db.transaction(() async {
      for (final t in ['routines', 'workouts', 'personal_records']) {
        await db.customStatement('UPDATE "$t" SET profile_id = ? WHERE profile_id = ?', [to, from]);
      }
      // Erfolge: ID enthält das Profil → neu anlegen, alte löschen.
      await db.customStatement(
        'INSERT OR IGNORE INTO unlocked_achievements (id, achievement_id, profile_id, unlocked_at, seen) '
        "SELECT ? || ':' || COALESCE(achievement_id, id), COALESCE(achievement_id, id), ?, unlocked_at, seen "
        'FROM unlocked_achievements WHERE profile_id = ?',
        [to, to, from],
      );
      await db.customStatement('DELETE FROM unlocked_achievements WHERE profile_id = ?', [from]);
      for (final key in [ProfileKeys.self, ProfileKeys.active]) {
        await db.customStatement(
          'UPDATE local_settings SET value = ? WHERE key = ? AND value = ?',
          [to, key, from],
        );
      }
      await db.customStatement('DELETE FROM profiles WHERE id = ?', [from]);
    });
