import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_fitness/data/app_database.dart';
import 'package:mai_fitness/data/repositories/profile_repository.dart';
import 'package:mai_fitness/data/repositories/routine_repository.dart';
import 'package:mai_fitness/data/repositories/workout_repository.dart';
import 'package:mai_fitness/hub/hub_adapter.dart';
import 'package:mai_fitness/hub/hub_service.dart';
import 'package:mai_hub_client/mai_hub_client.dart';

import 'helpers.dart';

/// Server im Kleinen: nimmt hochgeladene Datensätze an und verteilt sie
/// (ohne Krypto – die testet mai_hub_client selbst).
class FakeSpace {
  final records = <String, RemoteRecord>{};
  var rev = 0;

  /// Ausstehendes von [from] hochladen, wie HubSync es täte.
  Future<int> push(HubAdapter from, String spaceId, String node) async {
    final todo = await from.pending(spaceId);
    for (final l in todo) {
      final id = '${l.collection}/${l.key}';
      final cur = records[id];
      if ((cur?.rev ?? 0) != l.baseRev) continue; // Konflikt – erst abholen
      records[id] = RemoteRecord(
        collection: l.collection, key: l.key, hlc: l.hlc, node: node, by: 'usr_a',
        deleted: l.deleted, data: l.data, rev: ++rev,
      );
      await from.markPushed(spaceId, l.collection, l.key, rev, l.hlc);
    }
    return todo.length;
  }

  /// Alles seit dem Abhol-Stand bei [to] übernehmen.
  Future<void> pull(HubAdapter to, String spaceId) async {
    final since = await to.cursor(spaceId);
    final list = records.values.where((r) => r.rev > since).toList()..sort((a, b) => a.rev - b.rev);
    for (final r in list) {
      final wins = HubSync.remoteWins(r, await to.localVersion(spaceId, r.collection, r.key));
      await to.applyRemote(spaceId, r, apply: wins);
    }
    if (list.isNotEmpty) await to.saveCursor(spaceId, list.last.rev);
  }
}

void main() {
  const spaces = HubSpaces(fitness: 'spc_fit', profiles: 'spc_hub');

  Future<(AppDatabase, HubAdapter)> device(String node) async {
    final db = testDb();
    final adapter = HubAdapter(db, spaces: spaces, userId: 'usr_a')..deviceId = node;
    await db.activeProfileId();
    return (db, adapter);
  }

  Future<void> exchange(FakeSpace fit, FakeSpace hub, List<(HubAdapter, String)> devices) async {
    for (var i = 0; i < 3; i++) {
      for (final (a, node) in devices) {
        await hub.pull(a, 'spc_hub');
        await fit.pull(a, 'spc_fit');
        await hub.push(a, 'spc_hub', node);
        await fit.push(a, 'spc_fit', node);
      }
    }
  }

  test('Plan und Training wandern vollständig auf ein zweites Gerät', () async {
    final (a, aa) = await device('dev_a');
    final (b, ba) = await device('dev_b');
    addTearDown(a.close);
    addTearDown(b.close);
    final fit = FakeSpace();
    final hub = FakeSpace();

    // Beide Geräte gehören zum selben Konto: eigene Profile verknüpfen.
    for (final db in [a, b]) {
      final self = await ProfileRepository(db).selfId();
      await db.customStatement("UPDATE profiles SET user_id = 'usr_a' WHERE id = ?", [self]);
    }
    final routineId = await RoutineRepository(a).save(
      name: 'Ganzkörper',
      entries: const [PlanEntry('squat'), PlanEntry('push_up', sets: 2)],
    );
    final w = await WorkoutRepository(a).start(routineId: routineId, name: 'Ganzkörper');
    final view = (await WorkoutRepository(a).session(w))!;
    for (final s in view.exercises.expand((e) => e.sets)) {
      await WorkoutRepository(a).updateSet(s.id, weightKg: const Value(40), reps: const Value(10));
      await WorkoutRepository(a).setDone(s.id, true);
    }
    await WorkoutRepository(a).finish(w);

    await exchange(fit, hub, [(aa, 'dev_a'), (ba, 'dev_b')]);

    // Ein gemeinsames eigenes Profil …
    final pa = await a.select(a.profiles).get();
    final pb = await b.select(b.profiles).get();
    expect(pa.map((p) => p.id), pb.map((p) => p.id));
    expect(pa, hasLength(1));
    // … und dieselben Pläne und Trainings, dem Profil zugeordnet.
    final plans = await RoutineRepository(b).routines();
    expect(plans.single.name, 'Ganzkörper');
    final history = await WorkoutRepository(b).watchHistory().first;
    expect(history.single.sets, 5);
    expect(history.single.volumeKg, 5 * 40 * 10);
    expect(await (a.select(a.hubMeta)..where((m) => m.dirty.equals(true))).get(), isEmpty);
  });

  test('Löschen kommt als Grabstein an; spätere Änderung gewinnt', () async {
    final (a, aa) = await device('dev_a');
    final (b, ba) = await device('dev_b');
    addTearDown(a.close);
    addTearDown(b.close);
    final fit = FakeSpace();
    final hub = FakeSpace();
    final id = await RoutineRepository(a).save(name: 'A', entries: const [PlanEntry('squat')]);
    await exchange(fit, hub, [(aa, 'dev_a'), (ba, 'dev_b')]);
    expect(await b.select(b.routines).get(), hasLength(1));

    // Gleichzeitig: A benennt um, B (später) auch → B gewinnt überall.
    await a.customStatement("UPDATE routines SET name = 'von A' WHERE id = ?", [id]);
    await Future<void>.delayed(const Duration(milliseconds: 3));
    await b.customStatement("UPDATE routines SET name = 'von B' WHERE id = ?", [id]);
    await exchange(fit, hub, [(ba, 'dev_b'), (aa, 'dev_a')]);
    expect((await a.select(a.routines).getSingle()).name, 'von B');
    expect((await b.select(b.routines).getSingle()).name, 'von B');

    await a.customStatement('DELETE FROM routines WHERE id = ?', [id]);
    await exchange(fit, hub, [(aa, 'dev_a'), (ba, 'dev_b')]);
    expect(await b.select(b.routines).get(), isEmpty);
  });

  test('Profile im Hub-Format; unbekannte Felder bleiben erhalten', () async {
    final (a, aa) = await device('dev_a');
    addTearDown(a.close);
    final pending = await aa.pending('spc_hub');
    final p = pending.singleWhere((r) => r.collection == 'profile');
    expect(p.data.keys, containsAll(['name', 'kind', 'user_id', 'managed_by']));
    expect(await aa.pending('spc_fit'), isEmpty);

    // Ein Kind-Profil aus einer anderen App mit Avatar.
    await aa.applyRemote('spc_hub', const RemoteRecord(
      collection: 'profile', key: 'kid-1', hlc: 1 << 40, node: 'dev_x', by: 'usr_b', deleted: false, rev: 7,
      data: {'name': 'Lea', 'kind': 'child', 'avatar_blob': 'blob_1', 'managed_by': ['usr_b']},
    ), apply: true);
    await aa.applyRemote('spc_hub', const RemoteRecord(
      collection: 'family', key: 'main', hlc: 1 << 40, node: 'dev_x', by: 'usr_b', deleted: false, rev: 8,
      data: {'name': 'Familie Beispiel'},
    ), apply: true);
    final kid = await (a.select(a.profiles)..where((t) => t.id.equals('kid-1'))).getSingle();
    expect(kid.kind, 'child');
    await ProfileRepository(a).save(id: 'kid-1', name: 'Lea M.', kind: 'child');
    final out = (await aa.pending('spc_hub')).singleWhere((r) => r.key == 'kid-1');
    expect(out.data['name'], 'Lea M.');
    expect(out.data['avatar_blob'], 'blob_1');
    expect(out.data['managed_by'], ['usr_b']);
    expect(out.baseRev, 7);
  });

  test('Profile trennen Daten; Wechsel zeigt die Trainings des Profils', () async {
    final db = testDb();
    addTearDown(db.close);
    final profiles = ProfileRepository(db);
    final routines = RoutineRepository(db);
    await routines.save(name: 'Meins', entries: const [PlanEntry('squat')]);
    final kid = await profiles.save(name: 'Lea', kind: 'child');
    await profiles.setActive(kid);
    expect(await routines.routines(), isEmpty);
    await routines.save(name: 'Lea', entries: const [PlanEntry('push_up')]);
    expect((await routines.routines()).single.name, 'Lea');
    await profiles.setActive((await profiles.selfId())!);
    expect((await routines.routines()).single.name, 'Meins');
    expect(await profiles.delete((await profiles.selfId())!), isFalse);
    expect(await profiles.delete(kid), isTrue);
    expect(await db.select(db.routines).get(), hasLength(1));
  });

  // Gegen einen echten Server (siehe app-hub docs/CLIENT-GUIDE.md § 9):
  //   HUB_E2E_URL=http://localhost:8080 HUB_E2E_SETUP=dev flutter test test/hub_sync_test.dart
  final url = Platform.environment['HUB_E2E_URL'];
  test('Ende-zu-Ende: zwei Geräte, Familie, Profil-Abgleich', () async {
    HttpOverrides.global = null; // echte Verbindungen zulassen
    final info = await HubService.checkServer(url!);
    final suffix = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final a = testDb();
    final b = testDb();
    addTearDown(a.close);
    addTearDown(b.close);
    final ha = HubService(a, deviceName: 'Test A');
    final hb = HubService(b, deviceName: 'Test B');
    await RoutineRepository(a).save(name: 'Server-Plan', entries: const [PlanEntry('squat')]);
    await ha.register(
      server: url, handle: 'fit$suffix',
      setupCode: info['needs_setup'] == true ? Platform.environment['HUB_E2E_SETUP'] : null,
    );
    expect(ha.status, HubStatus.idle, reason: ha.lastError);
    await ha.createFamily('Familie Test');
    final link = HubLink.tryParse(await ha.createDeviceLink()) as DeviceLink;
    await hb.linkDevice(link);
    expect(hb.status, HubStatus.idle, reason: hb.lastError);
    expect((await RoutineRepository(b).routines()).single.name, 'Server-Plan');
    expect(hb.familyName, 'Familie Test');
    final pa = await ProfileRepository(a).all();
    final pb = await ProfileRepository(b).all();
    expect(pb.map((p) => p.id).toSet(), pa.map((p) => p.id).toSet());

    // Zweites Familienmitglied per Einladung: sieht nach Freigabe die
    // Profile der Familie, aber nicht die Trainingsdaten.
    final c = testDb();
    addTearDown(c.close);
    final hc = HubService(c, deviceName: 'Test C');
    final invite = HubLink.tryParse(await ha.createInvite()) as InviteLink;
    expect(invite.familyName, 'Familie Test');
    await hc.register(server: url, handle: 'fam$suffix', invite: invite);
    expect(hc.account!.pinned.values.single.verified, isTrue);
    await ha.syncNow(); // verpackt die Schlüssel für das neue Mitglied
    await hc.syncNow();
    expect(hc.status, HubStatus.idle, reason: hc.lastError);
    expect(hc.familyName, 'Familie Test');
    final pc = await ProfileRepository(c).all();
    expect(pc.map((p) => p.id), containsAll(pa.map((p) => p.id)));
    expect(pc, hasLength(2));
    await ha.syncNow();
    expect(await ProfileRepository(a).all(), hasLength(2));
    expect(await RoutineRepository(c).routines(), isEmpty);
    ha.dispose();
    hb.dispose();
    hc.dispose();
  }, skip: url == null ? 'HUB_E2E_URL nicht gesetzt' : false);
}
