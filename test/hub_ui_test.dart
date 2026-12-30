import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mai_fitness/app/services.dart';
import 'package:mai_fitness/features/hub/hub_page.dart';
import 'package:mai_fitness/features/profiles/profiles.dart';
import 'package:mai_fitness/features/settings/settings_page.dart';
import 'package:mai_fitness/l10n/l10n.dart';

import 'helpers.dart';

Future<void> _wait(WidgetTester tester, [int ms = 300]) async {
  await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _app(AppServices s, Widget home) => AppScope(
  services: s,
  child: MaterialApp(
    locale: AppLocale.german,
    supportedLocales: AppLocale.supported,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: home,
  ),
);

void main() {
  testWidgets('Einstellungen zeigen Profile, Familienserver und KI (aus)', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final s = AppServices(testDb());
    await tester.pumpWidget(_app(s, const SettingsPage()));
    await _wait(tester);
    await tester.scrollUntilVisible(find.text('KI über den Familienserver'), 200);
    expect(find.text('Nicht verbunden'), findsOneWidget);
    expect(find.text('Erst mit einem Familienserver verbinden.'), findsOneWidget);
    final sw = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, 'KI über den Familienserver'),
    );
    expect(sw.value, isFalse);
    expect(sw.onChanged, isNull);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester);
  });

  testWidgets('Familienserver: Verbinden-Formular je Weg', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final s = AppServices(testDb());
    await tester.pumpWidget(_app(s, const HubPage()));
    await _wait(tester);
    await tester.tap(find.text('Verbinden'));
    await _wait(tester);
    expect(find.text('Server-Adresse'), findsOneWidget);
    expect(find.text('Einrichtungscode (nur erstes Konto)'), findsOneWidget);
    await tester.tap(find.text('Gerät koppeln'));
    await _wait(tester);
    expect(find.text('Server-Adresse'), findsNothing);
    expect(find.text('Kopplungs-Link (maihub:1/link…)'), findsOneWidget);
    await tester.tap(find.text('Wiederherstellen'));
    await _wait(tester);
    expect(find.text('Wiederherstellungsschlüssel'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester);
  });

  testWidgets('Profile: anlegen und wechseln', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final s = AppServices(testDb());
    await tester.pumpWidget(_app(s, const ProfilesPage()));
    await _wait(tester);
    expect(find.text('Ich'), findsOneWidget);
    await tester.tap(find.text('Profil hinzufügen'));
    await _wait(tester);
    await tester.enterText(find.byType(TextField).first, 'Lea');
    await tester.tap(find.text('Kind'));
    await tester.tap(find.text('Speichern'));
    await _wait(tester);
    expect(find.text('Lea'), findsOneWidget);
    final lea = (await tester.runAsync(s.profiles.all))!.firstWhere((p) => p.name == 'Lea');
    expect(lea.kind, 'child');
    await tester.runAsync(() => s.profiles.setActive(lea.id));
    expect((await tester.runAsync(s.profiles.active))!.id, lea.id);
    await tester.pumpWidget(const SizedBox());
    await _wait(tester);
  });
}
