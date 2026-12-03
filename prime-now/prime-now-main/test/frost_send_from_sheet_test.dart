import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transfer/frost/frost_send_from_sheet.dart';
import 'package:prime_now/features/transfer/frost/frost_transfer_money.dart';

void main() {
  for (final note in ['', '*Card transfers may have additional fees.']) {
    testWidgets('sheet keeps one height on Accounts and Cards (note "$note")', (t) async {
      t.view.physicalSize = const Size(402, 874);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(skin: PNSkin.blue),
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => showSendFromSheet(c, need: 0, current: frostAccounts.first, cardsNote: note),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await t.pumpAndSettle();

      double top() => t.getTopLeft(find.text('Send from')).dy;
      final before = top();
      await t.tap(find.text('Cards'));
      await t.pumpAndSettle();
      expect(top(), before);
      await t.tap(find.text('Accounts'));
      await t.pumpAndSettle();
      expect(top(), before);
    });
  }
}
