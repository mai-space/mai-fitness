# Play Store: Fitness (Android)

Alles zum Herauskopieren in die Play Console (Store-Präsenz →
Haupteintrag im Play Store). Deutsch ist `de-DE`, Englisch `en-US`
(in der Play Console als Übersetzung hinzufügen).

| Datei | Feld in der Play Console | Vorgabe |
|---|---|---|
| `de-DE/title.txt`, `en-US/title.txt` | App-Name | max. 30 Zeichen (28 / 25) |
| `de-DE/short_description.txt`, `en-US/…` | Kurzbeschreibung | max. 80 Zeichen (74 / 77) |
| `de-DE/full_description.txt`, `en-US/…` | Vollständige Beschreibung | max. 4000 Zeichen (≈ 2970 / 2670) |
| `icon_512.png` | App-Symbol | 512 × 512 PNG, für beide Sprachen |
| `de-DE/feature_graphic.png`, `en-US/…` | Vorstellungsgrafik | 1024 × 500 PNG |
| `de-DE/phone_*.png`, `en-US/…` | Screenshots → Smartphone | 10 Stück, 1080 × 1920 PNG |
| `de-DE/release_notes.txt`, `en-US/…` | Release → Versionshinweise | max. 500 Zeichen (≈ 350 / 320) |
| – | Store-Einstellungen → Kontaktdaten: E-Mail | `joel@maispace.de` (Entwicklerkonto „maispace“) |

Reihenfolge der Screenshots = Dateiname (01 Heute, 02 Training läuft,
03 Anleitung, 04 Verlauf mit Prognose, 05 Fortschritt, 06 Einrichtung mit
Datenschutz-Punkten, 07 Erfolge, 08 Übungsbibliothek, 09 Profile der
Familie, 10 Familienserver – optional, Ende-zu-Ende verschlüsselt).

Datenschutzerklärung und Datensicherheit stehen nicht hier, sondern im
Projektordner `play-store/fitness/` (`play-console.md`); URL:
`https://mai-space.github.io/mai-fitness/datenschutz/`.

## Hinweise

- **Wear OS:** Die Beschreibung erwähnt Kachel und Komplikation. Lädst du die
  Uhr-App (`mai-fitness-wear.apk`) nicht mit hoch, die Zeile „Wear OS: …“
  unter „Dranbleiben“ bzw. „Keep going“ streichen.
- **Familienserver und KI:** Beschreibung und Versionshinweise nennen beides
  als optional. Die Datensicherheits-Angaben dazu stehen in
  `play-store/fitness/play-console.md` (Projektordner); vor dem Upload
  prüfen, dass Data safety und Datenschutzerklärung (Stand 30.12.2026) zum
  Build passen.
- **Keine Heilversprechen:** Die Texte beschreiben nur, was die App tut
  (Plan, Anleitung, Steigerung, Verlauf), und enthalten den Hinweis, dass sie
  keine Beratung ersetzt.

## Wie die Bilder entstehen

Keine echten Daten: Die Screenshots sind die echten Bildschirme der App,
gerendert in einem Flutter-Widget-Test mit einer frisch angelegten
In-Memory-Datenbank. Darin gibt es neben dem eigenen Profil die erfundenen
Profile „Sam“ und „Kim“ (Kind); das eigene Profil trainiert acht
Wochen lang den Einsteigerplan „Studio“; Gewichte und Wiederholungen kommen
aus der echten Steigerungslogik der App. Schrift ist Roboto wie auf Android;
Statusleiste und Systemleisten fehlen (für Play erlaubt).

Neu erzeugen (z. B. nach UI-Änderungen):

```bash
STORE_SCREENSHOTS=1 flutter test test/store/store_screenshots_test.dart
python3 tool/generate_icons.py   # icon_512.png (pip install cairosvg pillow)
```

Ohne `STORE_SCREENSHOTS=1` wird der Test übersprungen (normaler Testlauf
und CI bleiben unberührt). Datumsangaben in den Bildern richten sich nach
dem Tag der Erzeugung.
