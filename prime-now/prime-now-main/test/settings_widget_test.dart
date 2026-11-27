import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart';
import 'package:prime_now/features/dashboard/widgets/onboarding_header.dart' show OpeningSteps;
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/settings/settings_widget.dart';

const _open = SettingsProfile(biometricOn: true);
const _noAccount = SettingsProfile(stage: SettingsStage.noAccount);
const _opening = SettingsProfile(stage: SettingsStage.opening, openingDone: 2, openingNext: 'Face check');

Finder _pressable(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);

Future<List<String?>> _pump(WidgetTester t, TileSize size, SettingsState s) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  const row = 390.0 - 2 * PNSpace.edge;
  final opened = <String?>[];
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: HomeGrid.width(size, row),
            height: HomeGrid.height(size, row) - HomeGrid.labelHeight,
            child: SettingsWidget(size: size, settings: s, account: AccountState(), open: ([a]) => opened.add(a)),
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return opened;
}

void main() {
  test('Settings offers S, M and L; the Dock holds no apps (Bangla QR and Assistant)', () {
    expect(widgetSizesFor(PNApp.settings), [TileSize.s, TileSize.m, TileSize.l]);
    expect(HomeController().dock, isEmpty);
    expect(HomeController().layout.whereType<AppItem>().where((i) => i.app == PNApp.settings).single.size, TileSize.icon);
  });

  test('S shows the first that applies', () {
    expect(settingsNudge(SettingsState(_noAccount)), SettingsNudge.openAccount);
    expect(settingsNudge(SettingsState(_opening)), SettingsNudge.finishOpening);
    expect(settingsNudge(SettingsState(const SettingsProfile(biometricOn: false))), SettingsNudge.faceId);
    expect(settingsNudge(SettingsState(const SettingsProfile(nominees: []))), SettingsNudge.nominee);
    expect(settingsNudge(SettingsState(_open)), SettingsNudge.allSet);
    expect(shortLastLogin('4:30 PM, 13 Oct 2026'), '4:30 PM, 13 Oct');
  });

  testWidgets('S all set; turning Face ID off on the page shows the nudge straight away', (t) async {
    final s = SettingsState(_open);
    final opened = await _pump(t, TileSize.s, s);
    expect(find.text('All set'), findsOneWidget);
    expect(find.text(shortLastLogin(const SettingsProfile().lastLogin)), findsOneWidget);
    s.setBiometric(false);
    await t.pump();
    expect(find.text('Turn on Face ID'), findsOneWidget);
    expect(find.text('Faster, safer login'), findsOneWidget);
    await t.tap(find.text('Turn on Face ID'));
    expect(opened.last, SettingsAction.security); // the page's own switch, never from Home
  });

  testWidgets('S before the account: finish opening, with the steps', (t) async {
    final opened = await _pump(t, TileSize.s, SettingsState(_opening));
    expect(find.text('Finish opening'), findsOneWidget);
    expect(find.text('2 of 6 steps'), findsOneWidget);
    expect(t.widget<OpeningSteps>(find.byType(OpeningSteps)).done, 2);
    await t.tap(find.text('Finish opening'));
    expect(opened.last, SettingsAction.resume);
  });

  testWidgets('M: the header, My profile and My QR', (t) async {
    final opened = await _pump(t, TileSize.m, SettingsState(_open));
    expect(find.text('Mariah Khatun'), findsOneWidget);
    expect(find.text('Simplified account · ••9621'), findsOneWidget);
    await t.tap(_pressable('My QR'));
    expect(opened.last, SettingsAction.qr);
    await t.tap(_pressable('My profile'));
    expect(opened.last, SettingsAction.profile);
    await t.tap(_pressable('App Settings'));
    expect(opened.last, isNull);
    expect(find.text('Log out'), findsNothing);
  });

  testWidgets('M before the account: Hi, the phone and Finish opening', (t) async {
    await _pump(t, TileSize.m, SettingsState(_opening));
    expect(find.text('Hi, Mariah'), findsOneWidget);
    expect(find.text('+880 17•• ••• 902'), findsOneWidget);
    expect(_pressable('Finish opening · 2 of 6'), findsOneWidget);
    expect(_pressable('My QR'), findsNothing);
  });

  testWidgets('L: the page’s four rows and status lines; each opens its page', (t) async {
    final s = SettingsState(_open);
    final opened = await _pump(t, TileSize.l, s);
    expect(find.text('••9621 · number, branch and limits'), findsOneWidget);
    expect(find.text(nomineesLine(_open.nominees)), findsOneWidget);
    expect(find.text('mPIN, username, Face ID on'), findsOneWidget);
    expect(find.text('English · Transparent · Purple · notifications on'), findsOneWidget);
    expect(find.text('Account services'), findsNothing);
    expect(find.text('Log out'), findsNothing);
    s.setLanguage(SettingsLanguage.bangla);
    await t.pump();
    expect(find.text('Bangla · Transparent · Purple · notifications on'), findsOneWidget);
    await t.tap(find.text('Security'));
    expect(opened.last, SettingsAction.security);
    await t.tap(find.text('Nominees'));
    expect(opened.last, SettingsAction.nominees);
  });

  testWidgets('L before the account: Open your account, Preferences, Help and legal', (t) async {
    final opened = await _pump(t, TileSize.l, SettingsState(_noAccount));
    expect(find.text('Open your account'), findsWidgets);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('Help and legal'), findsOneWidget);
    expect(find.text('Nominees'), findsNothing);
    await t.tap(find.text('Help and legal'));
    expect(opened.last, SettingsAction.help);
  });

  testWidgets('Home wires the widget to the page’s state', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = SettingsState(_open);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(
          body: SizedBox(
            width: 358,
            height: 170,
            child: widgetFor(
              PNApp.settings,
              TileSize.m,
              const HomeSettings(),
              WidgetHooks(open: (_, [_]) {}, appSettings: s, account: AccountState()),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(SettingsWidget), findsOneWidget);
    expect(find.text('Mariah Khatun'), findsOneWidget);
  });
}
