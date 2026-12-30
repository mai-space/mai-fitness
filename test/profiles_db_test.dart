import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  test('neue Datenbank hat ein eigenes, aktives Profil', () async {
    final db = testDb();
    addTearDown(db.close);
    final profiles = await db.select(db.profiles).get();
    expect(profiles, hasLength(1));
    expect(await db.activeProfileId(), profiles.single.id);
  });

  test('Trigger führen den Sync-Stand (Änderung, Grabstein)', () async {
    final db = testDb();
    addTearDown(db.close);
    await db.customStatement(
      "INSERT INTO routines (id, name, created_at) VALUES ('r1', 'A', 0)",
    );
    var meta = await (db.select(db.hubMeta)
          ..where((m) => m.collection.equals('routines')))
        .getSingle();
    expect(meta.dirty, isTrue);
    expect(meta.hlc, greaterThan(0));
    final first = meta.hlc;
    await db.customStatement("UPDATE routines SET name = 'B' WHERE id = 'r1'");
    meta = await (db.select(db.hubMeta)
          ..where((m) => m.collection.equals('routines')))
        .getSingle();
    expect(meta.hlc, greaterThan(first));
    // Nie hochgeladen → Löschen hinterlässt keinen Grabstein.
    await db.customStatement("DELETE FROM routines WHERE id = 'r1'");
    expect(
      await (db.select(db.hubMeta)..where((m) => m.collection.equals('routines'))).get(),
      isEmpty,
    );
    // Hochgeladen → Grabstein.
    await db.customStatement(
      "INSERT INTO routines (id, name, created_at) VALUES ('r2', 'A', 0)",
    );
    await db.customStatement(
      "UPDATE hub_meta SET rev = 3, dirty = 0 WHERE key = 'r2'",
    );
    await db.customStatement("DELETE FROM routines WHERE id = 'r2'");
    meta = await (db.select(db.hubMeta)..where((m) => m.key.equals('r2'))).getSingle();
    expect(meta.deleted, isTrue);
    expect(meta.dirty, isTrue);
    expect(meta.rev, 3);
  });
}
