# Fitness (mai-fitness) — Hinweise für Änderungen

Lokaler, verschlüsselter Trainingsbegleiter (Flutter, Android). Gleiche
Prinzipien und gleicher Stack wie die anderen Mai-Apps. Angezeigter Name
„Fitness“ (ohne „Mai“), Paket `space.mai.mai_fitness`, CI-Artefakt
`mai-fitness.apk`. UI Deutsch/Englisch nach Systemsprache.
Konzept: `project-docs/KONZEPT.md`.

## Datenschutz (Pflicht)

- Keine echten Trainings- oder Körperdaten ins Repo (Sicherungen, Exporte,
  Screenshots). `.gitignore` blockt `*.maifit`, `*.csv` — nicht aufweichen.
- INTERNET nur für den optionalen, selbst gehosteten Familienserver
  (Mai Hub, `lib/hub/`): Verbindungen ausschließlich zur vom Nutzer
  eingetragenen Adresse, nur HTTPS (`network_security_config.xml`; Klartext
  nur im Debug-Build für localhost/Emulator). Ohne Konto kein Netzverkehr.
  Kein Android-Backup (`allowBackup=false`, `data_extraction_rules.xml`),
  keine Analytics.
- KI nur über das Gateway des Familienservers, Standard aus
  (`SettingKeys.aiEnabled`), vor dem ersten Einschalten erklären. Gesendet
  wird nur das Nötigste (`domain/plan_coach.dart`: Übungen, Ziele, letzte
  Leistungen – keine Namen); die KI schlägt vor, der Nutzer übernimmt.

## Rückwärtskompatibilität (ab dem ersten verteilten Build Pflicht)

- **Datenbank (drift, `lib/data/app_database.dart`)**
  - Nur additive Migrationen: neue Tabellen, neue Spalten *nullable oder mit
    Default*. Niemals Spalten/Tabellen löschen, umbenennen oder Typ ändern.
  - Jede Änderung: `schemaVersion` +1 und ein eigener Block `if (from < n)`
    in `onUpgrade` (strikt aufsteigend, alte Blöcke nie ändern).
  - Vor der Änderung das alte Schema als `test/migrations/v<alt>.sql`
    sichern (= `test/schema/current.sql`) und einen Migrationstest
    `v<alt> → v<neu>` mit Bestandsdaten ergänzen.
  - Enums (`intEnum`: `Equipment`, `Tracking`, `Muscle`) nur am Ende
    erweitern — gespeichert wird der Index.
  - IDs der eingebauten Übungen (`lib/domain/exercises/catalog_data.dart`)
    und Erfolge (`achievements.dart`) nie ändern — Verlauf und Erfolge
    hängen daran. Neue nur ergänzen.
  - Danach: `dart run build_runner build --delete-conflicting-outputs` und
    `UPDATE_SCHEMA=1 flutter test test/schema_contract_test.dart`.
- **Sicherungen (`packages/mai_backup_format`, `backup_service_io.dart`)** —
  ältere Sicherungen müssen wiederherstellbar bleiben (Restore migriert).
  Manifest nur erweitern; `app` bleibt `mai_fitness`.
- **Widget-Stand (`lib/home_widgets/widget_snapshot.dart`)** — JSON nur
  erweitern (`v` bleibt 1); die native Seite ignoriert Unbekanntes.
- **Einstellungen** — gespeicherte Werte tolerant lesen.
- **Profile (ab v2)** — Tabelle `profiles` spiegelt die Sammlung `profile`
  des Hub-Bereichs `hub` (app-hub `docs/PROTOCOL.md` § 9). `routines`,
  `workouts`, `personal_records`, `unlocked_achievements` tragen
  `profile_id`; Abfragen filtern über `db.activeProfile` (Unterabfrage auf
  `local_settings.active_profile`, damit Streams beim Wechsel neu laden).
  Neue profilbezogene Tabellen in `AppDatabase.profileTables` aufnehmen und
  in Abfragen filtern. Unbekannte Profilfelder liegen in `extra` und gehen
  unverändert zurück.
- **Hub-Sync (`lib/hub/`, Paket `mai_hub_client` aus `mai-space/app-hub`)**
  — Sammlung = Tabellenname (nie umbenennen; Profile heißen `profile`),
  Schlüssel = `id`, `d` = Zeile mit SQL-Spaltennamen. Den Sync-Stand
  (`hlc`/`rev`/`dirty`/`node`/Grabstein) pflegen SQL-Trigger in `hub_meta`
  für alle Tabellen in `AppDatabase.syncTables` – neue geteilte Tabellen
  dort aufnehmen (Trigger kommen per Migration). `hub_kv` enthält den
  geheimen Anmeldestand: nie sichern, nie wiederherstellen (siehe
  `backup_service_io.dart`). Fitness-Daten liegen im persönlichen
  `fitness`-Space, Profile im Familien-`hub`-Space (ohne Familie im
  persönlichen).
- **Mai Launcher (`SummaryProvider`, Authority `space.mai.mai_fitness.summary`, Spalte
  `json`)** — liefert den Widget-Stand nur an `space.mai.*`-Apps mit gleicher
  Signatur. Authority, Spalte und Stand-Format nie ändern (nur erweitern);
  der Launcher kann eine ältere oder neuere Version sein.

## Arbeitsweise

- Rechenlogik (Steigerung, Statistik, Prognose, Erfolge, Plan) ist reines
  Dart in `lib/domain/` und vollständig getestet — neue Regeln immer mit Test.
- Strings: `lib/l10n/parts/<bereich>.<de|en>.json` (neue Schlüssel anhängen),
  dann `python3 tool/merge_arb.py && flutter gen-l10n`.
- Prüfen vor jedem Commit: `flutter analyze` (sauber) und `flutter test`
  (komplett grün); bei Änderungen an `packages/mai_backup_format` dort
  `dart analyze --fatal-infos && dart test`.
- Kein `dart format` auf ganze bestehende Dateien (erzeugt fremde Diffs).
- Release-Builds laufen mit R8: neue native Bibliotheken ggf. in
  `android/app/proguard-rules.pro` (anlegen und in `build.gradle.kts`
  eintragen) absichern.
- Kommentare im Code auf Deutsch.
