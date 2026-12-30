import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:mai_hub_client/mai_hub_client.dart';

import '../data/app_database.dart';
import 'hub_adapter.dart';

/// App-Kennung im Hub (Protokoll § 8).
const hubApp = 'fitness';

/// Schlüssel in `hub_kv`.
abstract final class HubKeys {
  static const account = 'account';
  static const spaceFitness = 'space:fitness';
  static const spacePersonalHub = 'space:hub:personal';
  static const spaceProfiles = 'space:profiles';
  static const familyId = 'family_id';
  static const lastSync = 'last_sync';
  static const aiNoticeSeen = 'ai_notice_seen';
}

enum HubStatus { off, idle, syncing, error }

/// Familie aus Sicht dieses Kontos.
class HubFamily {
  const HubFamily({
    required this.id,
    required this.isAdmin,
    required this.aiApps,
    required this.members,
  });

  final String id;
  final bool isAdmin;
  final List<String> aiApps;

  /// Handles der Mitglieder.
  final List<String> members;

  bool get aiForFitness => aiApps.contains(hubApp) || aiApps.contains('*');
}

/// Verbindung zum selbst gehosteten Familienserver (Mai Hub).
///
/// Ohne Konto passiert nichts: keine Verbindung, kein Netzverkehr. Mit Konto
/// wird beim Start, beim Zurückkehren in die App, kurz nach lokalen
/// Änderungen und alle 15 Minuten im Vordergrund abgeglichen.
class HubService extends ChangeNotifier {
  HubService(this.db, {this.deviceName = 'Android'});

  final AppDatabase db;
  final String deviceName;

  HubAccount? _account;
  HubApi? _api;
  HubSync? _sync;
  HubAdapter? _adapter;

  HubStatus status = HubStatus.off;
  String? lastError;
  DateTime? lastSync;
  String familyName = '';
  List<HubFamily> families = const [];

  /// Gerade gültiger Kopplungsfehler „Identität geändert“ (laut warnen).
  IdentityChangedException? identityWarning;

  Timer? _debounce;
  Timer? _periodic;
  StreamSubscription<void>? _changes;
  bool _again = false;

  HubAccount? get account => _account;
  HubApi? get api => _api;
  bool get connected => _account != null;

  // ---------------------------------------------------------------------------
  // Start/Stopp
  // ---------------------------------------------------------------------------

  /// Gespeicherten Anmeldestand laden und Sync einplanen.
  Future<void> start() async {
    final raw = await _kv(HubKeys.account);
    if (raw == null) return;
    try {
      _use(await HubAccount.decode(raw));
    } catch (e) {
      lastError = '$e';
      status = HubStatus.error;
      notifyListeners();
      return;
    }
    final last = int.tryParse(await _kv(HubKeys.lastSync) ?? '');
    if (last != null) lastSync = DateTime.fromMillisecondsSinceEpoch(last);
    familyName = await _familyName();
    status = HubStatus.idle;
    notifyListeners();
    _watch();
    unawaited(syncNow());
  }

  void _use(HubAccount acc) {
    _account = acc;
    _api = HubApi(acc);
    _adapter = HubAdapter(db, spaces: const HubSpaces(), userId: acc.userId)..deviceId = acc.deviceId;
    _sync = HubSync(_api!, _adapter!);
  }

  void _watch() {
    _changes ??= db
        .tableUpdates(TableUpdateQuery.onAllTables([
          for (final t in db.allTables)
            if (AppDatabase.syncTables.contains(t.actualTableName)) t,
        ]))
        .listen((_) {
          // Übernommene fremde Stände lösen keinen weiteren Abgleich aus.
          if (!syncing) scheduleSync();
        });
    _periodic ??= Timer.periodic(const Duration(minutes: 15), (_) => syncNow());
  }

  /// Kurz nach lokalen Änderungen abgleichen (entprellt).
  void scheduleSync() {
    if (!connected) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), syncNow);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _periodic?.cancel();
    _changes?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Verbinden
  // ---------------------------------------------------------------------------

  /// Adresse normalisieren: ohne Schrägstrich am Ende, ohne Schema → https.
  static String normalizeServer(String raw) {
    var s = raw.trim().replaceAll(RegExp(r'/+$'), '');
    if (!s.contains('://')) s = 'https://$s';
    return s;
  }

  /// Server prüfen (Protokoll 1, Kryptosuite `mai-hub-1`).
  static Future<Map<String, dynamic>> checkServer(String server) async {
    final info = await HubApi.info(server);
    final crypto = (info['crypto'] as List?) ?? const [];
    if (info['protocol'] != 1 || !crypto.contains('mai-hub-1')) {
      throw const HubCryptoException('incompatible');
    }
    return info;
  }

  /// Neues Konto (erstes Gerät). Mit [invite] tritt es gleich der Familie bei.
  Future<void> register({
    required String server,
    required String handle,
    String? setupCode,
    InviteLink? invite,
  }) async {
    final acc = await HubAccount.create(
      server: server, app: hubApp, handle: handle.trim().toLowerCase(),
      identity: await Identity.generate(),
    );
    final reg = await HubApi.register(acc,
        setupCode: setupCode, inviteCode: invite?.code, deviceName: deviceName);
    if (invite != null) {
      await _pinInviter(acc, (reg['families'] as List?) ?? const [], invite.fingerprint);
    }
    await _connected(acc);
  }

  /// Bestehendes Konto tritt per Einladung einer Familie bei.
  Future<void> acceptInvite(InviteLink invite) async {
    final api = _api!;
    final fam = await api.acceptInvite(invite.code);
    await _pinInviter(api.account, [fam], invite.fingerprint);
    await _save(api.account);
    await _kvDelete(HubKeys.spaceProfiles);
    await syncNow();
  }

  /// Sicherheitscode der Einladung mit dem Admin der Familie vergleichen und
  /// dessen Identität als geprüft merken.
  Future<void> _pinInviter(HubAccount acc, List<dynamic> fams, String fingerprint) async {
    for (final f in fams.whereType<Map>()) {
      for (final m in ((f['members'] as List?) ?? const []).whereType<Map>()) {
        if (m['user_id'] == acc.userId || m['identity'] is! Map) continue;
        final id = PublicIdentity.fromJson((m['identity'] as Map).cast<String, dynamic>());
        if ((await id.fingerprint()).replaceAll(' ', '') == fingerprint) {
          acc.pin(m['user_id'] as String, id, verified: true);
        }
      }
    }
  }

  /// Weiteres Gerät/weitere Mai-App per Kopplungs-Link (`maihub:1/link`).
  Future<void> linkDevice(DeviceLink link) async {
    final secret = await HubApi.fetchLink(link);
    await _fromSecret(secret, link.server);
  }

  /// Wiederherstellung mit Wiederherstellungsschlüssel.
  Future<void> recover({required String server, required String handle, required String recoveryKey}) async {
    final secret = await HubApi.recover(server, handle.trim().toLowerCase(), recoveryKey);
    await _fromSecret(secret, server);
  }

  Future<void> _fromSecret(Map<String, dynamic> secret, String server) async {
    final acc = await HubAccount.create(
      server: (secret['server'] as String?) ?? server, app: hubApp,
      handle: secret['handle'] as String, identity: await Identity.fromSecret(secret),
    );
    acc.userId = secret['user_id'] as String;
    await HubApi.enroll(acc, deviceName: deviceName);
    await _connected(acc);
  }

  Future<void> _connected(HubAccount acc) async {
    await _save(acc);
    _use(acc);
    status = HubStatus.idle;
    lastError = null;
    notifyListeners();
    _watch();
    await syncNow();
  }

  Future<void> _save(HubAccount acc) => _setKv(HubKeys.account, acc.encode());

  /// Wiederherstellungsschlüssel erzeugen (zum Aufschreiben).
  Future<String> setupRecovery() => _api!.setupRecovery();

  /// Kopplungs-Link für ein weiteres Gerät oder eine andere Mai-App.
  Future<String> createDeviceLink() async => (await _api!.createDeviceLink()).encode();

  /// Familie gründen; Name liegt verschlüsselt im hub-Familien-Space.
  Future<void> createFamily(String name) async {
    final fam = await _api!.createFamily();
    final id = fam['family_id'] as String;
    await _setKv(HubKeys.familyId, id);
    await _kvDelete(HubKeys.spaceProfiles);
    await _writeHubData('family', 'main', {'name': name.trim()});
    await syncNow();
  }

  /// Einladungs-Link für ein Familienmitglied.
  Future<String> createInvite() async {
    final id = families.isEmpty ? await _kv(HubKeys.familyId) : families.first.id;
    if (id == null) throw StateError('no family');
    return (await _api!.createInvite(id, familyName: familyName)).encode();
  }

  /// KI für Fitness in der Familie freigeben (nur Admin).
  Future<void> setFamilyAi(HubFamily f, bool on) async {
    final apps = {...f.aiApps};
    on ? apps.add(hubApp) : apps.remove(hubApp);
    await _api!.setFamilySettings(f.id, aiApps: apps.toList());
    await _refreshFamilies();
    notifyListeners();
  }

  /// Gerät abmelden: lokaler Anmeldestand und Sync-Stand werden verworfen,
  /// die Daten auf dem Gerät bleiben.
  Future<void> disconnect() async {
    _debounce?.cancel();
    _periodic?.cancel();
    _periodic = null;
    await _changes?.cancel();
    _changes = null;
    await db.transaction(() async {
      await db.delete(db.hubKv).go();
      // Alles gilt wieder als neu (für eine spätere Verbindung).
      await db.customStatement("DELETE FROM hub_meta WHERE deleted = 1 OR collection IN ('family', 'diet', 'pref')");
      await db.customStatement('UPDATE hub_meta SET rev = 0, dirty = 1');
      await db.customStatement('UPDATE profiles SET user_id = NULL WHERE user_id = ?', [_account?.userId ?? '']);
    });
    _account = null;
    _api = null;
    _sync = null;
    _adapter = null;
    status = HubStatus.off;
    lastSync = null;
    lastError = null;
    families = const [];
    familyName = '';
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Abgleich
  // ---------------------------------------------------------------------------

  bool get syncing => status == HubStatus.syncing;

  /// Jetzt abgleichen. Läuft schon ein Abgleich, folgt direkt danach einer.
  Future<void> syncNow() async {
    if (!connected) return;
    if (syncing) {
      _again = true;
      return;
    }
    status = HubStatus.syncing;
    notifyListeners();
    try {
      do {
        _again = false;
        await _syncOnce();
      } while (_again);
      lastSync = DateTime.now();
      await _setKv(HubKeys.lastSync, '${lastSync!.millisecondsSinceEpoch}');
      lastError = null;
      identityWarning = null;
      status = HubStatus.idle;
    } on IdentityChangedException catch (e) {
      identityWarning = e;
      lastError = '$e';
      status = HubStatus.error;
    } catch (e) {
      lastError = '$e';
      status = HubStatus.error;
    }
    familyName = await _familyName();
    notifyListeners();
  }

  Future<void> _syncOnce() async {
    final sync = _sync!;
    final acc = _account!;
    final adapter = _adapter!;
    await _refreshFamilies();
    // Spaces sicherstellen (finden oder anlegen).
    final fitness = await _space(HubKeys.spaceFitness, () => sync.ensureSpace(kind: 'personal'));
    final personalHub = await _space(HubKeys.spacePersonalHub, () => sync.ensureSpace(kind: 'personal', app: 'hub'));
    String profiles = personalHub;
    if (families.isNotEmpty) {
      final fam = families.first;
      await _setKv(HubKeys.familyId, fam.id);
      final s = await sync.ensureSpace(kind: 'family', familyId: fam.id, app: 'hub');
      final id = s['space_id'] as String;
      try {
        await sync.keys(id);
        profiles = id; // Schlüssel da → Profile gehören in die Familie
      } on StateError {
        // Noch kein Schlüssel: „Warte auf Freigabe durch ein Familienmitglied“.
      }
    }
    final before = await _kv(HubKeys.spaceProfiles);
    if (before != profiles) {
      // Profile ziehen in einen anderen Space um: dort alles neu hochladen.
      await db.customStatement(
        "UPDATE hub_meta SET rev = 0, dirty = 1 WHERE collection IN ('profiles', 'family', 'diet', 'pref') AND deleted = 0",
      );
      await _setKv(HubKeys.spaceProfiles, profiles);
    }
    adapter
      ..spaces = HubSpaces(fitness: fitness, profiles: profiles)
      ..userId = acc.userId;
    // Eigenes Profil mit dem Konto verknüpfen.
    final self = await _setting(ProfileKeys.self);
    if (self != null) {
      await db.customStatement(
        'UPDATE profiles SET user_id = ? WHERE id = ? AND (user_id IS NULL OR user_id != ?)',
        [acc.userId, self, acc.userId],
      );
    }
    // Mehrere Runden, falls mehr als ein Stapel aussteht.
    for (var round = 0; round < 50; round++) {
      await sync.syncAll();
      final left = await (db.select(db.hubMeta)..where((m) => m.dirty.equals(true))..limit(1)).get();
      if (left.isEmpty) break;
    }
    await _save(acc); // gemerkte Identitäten (TOFU)
  }

  Future<String> _space(String key, Future<Map<String, dynamic>> Function() ensure) async {
    final known = await _kv(key);
    if (known != null) return known;
    final s = await ensure();
    final id = s['space_id'] as String;
    await _setKv(key, id);
    return id;
  }

  Future<void> _refreshFamilies() async {
    final list = await _api!.families();
    families = [
      for (final f in list)
        HubFamily(
          id: f['family_id'] as String,
          isAdmin: f['role'] == 'admin',
          aiApps: (((f['settings'] as Map?)?['ai_apps'] as List?) ?? const []).whereType<String>().toList(),
          members: [
            for (final m in ((f['members'] as List?) ?? const []).whereType<Map>())
              if (m['handle'] is String) m['handle'] as String,
          ],
        ),
    ];
  }

  Future<String> _familyName() async {
    final row = await (db.select(db.hubMeta)
          ..where((m) => m.collection.equals('family') & m.key.equals('main')))
        .getSingleOrNull();
    if (row?.data == null) return '';
    try {
      return ((jsonDecode(row!.data!) as Map)['name'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Eintrag einer Sammlung ohne eigene Tabelle (z. B. `family/main`).
  Future<void> _writeHubData(String collection, String key, Map<String, dynamic> data) async {
    final hlc = (await db
                .customSelect('SELECT COALESCE(MAX(hlc), 0) AS h FROM hub_meta')
                .getSingle())
            .read<int>('h') +
        1;
    final now = DateTime.now().millisecondsSinceEpoch << 16;
    await db.customStatement(
      'INSERT INTO hub_meta (collection, key, hlc, rev, dirty, node, deleted, data) '
      "VALUES (?, ?, ?, 0, 1, '', 0, ?) "
      'ON CONFLICT(collection, key) DO UPDATE SET hlc = excluded.hlc, dirty = 1, '
      "node = '', deleted = 0, data = excluded.data",
      [collection, key, hlc > now ? hlc : now, jsonEncode(data)],
    );
    if (collection == 'family') familyName = (data['name'] as String?) ?? '';
  }

  // ---------------------------------------------------------------------------
  // KI (§ 11)
  // ---------------------------------------------------------------------------

  /// Ist die KI des Familienservers für Fitness nutzbar?
  Future<bool> aiAvailable() async {
    if (!connected) return false;
    final info = await _api!.aiInfo();
    return info['enabled'] == true && info['allowed'] == true;
  }

  /// Strukturierte Anfrage an das Familienmodell (Gemma).
  Future<Map<String, dynamic>> aiJson({
    required String system,
    required Map<String, dynamic> input,
    required Map<String, dynamic> schema,
  }) async {
    final out = await _api!.aiChat([
      {'role': 'system', 'content': system},
      {'role': 'user', 'content': jsonEncode(input)},
    ], format: schema, temperature: 0.3);
    final decoded = jsonDecode(_stripFence(out));
    if (decoded is! Map) throw const FormatException('not an object');
    return decoded.cast<String, dynamic>();
  }

  static String _stripFence(String s) {
    final t = s.trim();
    if (!t.startsWith('```')) return t;
    return t.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '').replaceFirst(RegExp(r'```\s*$'), '');
  }

  // ---------------------------------------------------------------------------
  // Speicher
  // ---------------------------------------------------------------------------

  Future<String?> _kv(String key) async {
    final row = await (db.select(db.hubKv)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  Future<void> _setKv(String key, String value) =>
      db.into(db.hubKv).insertOnConflictUpdate(HubKvData(key: key, value: value));

  Future<void> _kvDelete(String key) => (db.delete(db.hubKv)..where((t) => t.key.equals(key))).go();

  Future<bool> flag(String key) async => await _kv(key) == '1';
  Future<void> setFlag(String key, bool v) => _setKv(key, v ? '1' : '0');

  Future<String?> _setting(String key) async {
    final row = await (db.select(db.localSettings)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }
}
