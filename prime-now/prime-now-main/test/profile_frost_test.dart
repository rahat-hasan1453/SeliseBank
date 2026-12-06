import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/home/home_frost.dart';
import 'package:prime_now/features/profile/frost/frost_profile_widgets.dart';
import 'package:prime_now/features/settings/settings_data.dart';

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
  await t.pump(const Duration(milliseconds: 100));
}

/// Home's shader never stops, so step time instead of settling.
Future<void> _wait(WidgetTester t, [int ms = 600]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _openProfile(WidgetTester t) async {
  await _pump(t);
  await t.tap(find.bySemanticsLabel('Profile'));
  await _wait(t);
}

void main() {
  testWidgets('the Home photo opens Profile, and its buttons open My profile and My QR', (t) async {
    await _openProfile(t);
    expect(find.text('Profile'), findsNothing); // no title
    expect(find.text('Mariah Khatun'), findsOneWidget);
    expect(find.text('@mariah.k'), findsOneWidget);
    for (final row in ['Security', 'Account settings', 'Language', 'Help', 'Log out']) {
      expect(find.text(row), findsOneWidget);
    }
    expect(find.text('Theme'), findsNothing); // the app is dark only

    await t.tap(find.bySemanticsLabel('View profile'));
    await _wait(t);
    expect(find.text('Customer ID 2605710'), findsWidgets); // Profile may still show under it
    expect(find.text('Communication address'), findsOneWidget);
    expect(find.text('20 •• ••••'), findsOneWidget); // date of birth, masked
    expect(find.text('Not available'), findsOneWidget); // TFN
    await t.tap(find.bySemanticsLabel('Back').last);
    await _wait(t);

    await t.tap(find.bySemanticsLabel('My QR'));
    await _wait(t);
    // My QR opens as its own page: titled My QR, no Scan QR tab, a back button.
    expect(find.text('My QR'), findsWidgets);
    expect(find.text('Scan & Pay'), findsNothing);
    expect(find.text('Scan QR'), findsNothing);
    expect(find.text('Generate QR with amount'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Back').last);
    await _wait(t);
    expect(find.text('@mariah.k'), findsOneWidget); // back on Profile
    expect(t.takeException(), isNull);
  });

  testWidgets('a new name from My profile shows on Profile; a half name is refused', (t) async {
    addTearDown(() => frostProfile.setName(const SettingsProfile().name));
    await _openProfile(t);
    await t.tap(find.bySemanticsLabel('View profile'));
    await _wait(t);
    await t.tap(find.text('Edit').first); // Name
    await _wait(t);
    final field = find.byType(TextField);
    await t.enterText(field, 'Mariah');
    await t.tap(find.text('Save'));
    await t.pump();
    expect(find.text('Write your first and last name'), findsOneWidget);
    await t.enterText(field, 'Mariah Rahman');
    await t.tap(find.text('Save'));
    await _wait(t, 1200); // the sheet slides away
    expect(find.text('Mariah Rahman'), findsNWidgets(2)); // My profile's heading and its Name row
    await t.tap(find.bySemanticsLabel('Back').last);
    await _wait(t, 1200);
    expect(find.text('Communication address'), findsNothing);
    expect(find.text('Mariah Rahman'), findsOneWidget); // Profile's identity card
    expect(t.takeException(), isNull);
  });

  testWidgets('the language switch picks বাং', (t) async {
    addTearDown(() => frostProfile.setLanguage(SettingsLanguage.english));
    await _openProfile(t);
    expect(frostProfile.language, SettingsLanguage.english);
    await t.tap(find.text('বাং'));
    await t.pump(const Duration(milliseconds: 300));
    expect(frostProfile.language, SettingsLanguage.bangla);
    expect(t.takeException(), isNull);
  });
}
