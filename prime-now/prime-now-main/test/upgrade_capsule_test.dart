import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart';
import 'package:prime_now/features/dashboard/widgets/upgrade_capsule.dart';
import 'package:prime_now/features/upgrade/upgrade_screen.dart';

class _MemoryStore implements HomeStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String json) async {}
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(
  WidgetTester t, {
  AccountState? account,
  HomeStage stage = HomeStage.returning,
  OnboardingStage onboarding = OnboardingStage.none,
}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: DashboardScreen(account: account, stage: stage, onboarding: onboarding, homeStore: _MemoryStore()),
    ),
  );
  await _settle(t);
}

final _line = find.text('Raise your limits');

/// The fixed "Raise your limits" line on Home: Simplified accounts only,
/// from stage 1, never a widget, gone after the upgrade.
void main() {
  for (final s in HomeStage.values.where((s) => s != HomeStage.latest)) {
    testWidgets('Simplified at ${s.label}: the capsule shows', (t) async {
      await _pump(t, stage: s);
      expect(_line, findsOneWidget);
      expect(find.text('Simplified account'), findsOneWidget);
    });
  }

  testWidgets('Latest release is a Regular account: no capsule', (t) async {
    await _pump(t, stage: HomeStage.latest);
    expect(_line, findsNothing);
  });

  for (final o in [OnboardingStage.openAccount, OnboardingStage.resume]) {
    testWidgets('Before the account is open (${o.label}): no capsule', (t) async {
      await _pump(t, onboarding: o);
      expect(_line, findsNothing);
    });
  }

  testWidgets('A Regular account never shows it', (t) async {
    await _pump(t, account: AccountState(simplified: false));
    expect(_line, findsNothing);
  });

  testWidgets('A tap opens the upgrade; finishing it removes the capsule once Home shows', (t) async {
    final account = AccountState();
    addTearDown(account.dispose);
    await _pump(t, account: account);
    await t.tap(_line);
    await _settle(t);
    expect(find.byType(UpgradeView), findsOneWidget);

    // Upgraded while the flow still covers Home: the capsule waits.
    account.upgradeToRegular();
    await _settle(t);
    expect(find.byType(UpgradeCapsule, skipOffstage: false), findsOneWidget);
    expect(_line.hitTestable(), findsNothing);

    Navigator.of(t.element(find.byType(UpgradeView))).pop();
    await _settle(t);
    expect(_line, findsNothing);
  });

  testWidgets('Not a widget: a long-press does nothing (no Home menu, no Edit Home)', (t) async {
    await _pump(t);
    await t.longPress(_line);
    await _settle(t);
    expect(find.text('Edit Home Screen'), findsNothing);
    expect(find.text('Add Widget'), findsNothing);
    expect(find.text('Done'), findsNothing);
    expect(find.byType(UpgradeView), findsNothing);
  });
}
