import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/account/frost/frost_account_data.dart' as ad;
import 'package:prime_now/features/history/frost_history_data.dart';
import 'package:prime_now/features/history/frost_ledger.dart';
import 'package:prime_now/features/transfer/frost/frost_transfer_money.dart' as tm;

void main() {
  setUp(FrostLedger.instance.reset);
  tearDown(FrostLedger.instance.reset);

  test('the transfer, account and Home sets are the same accounts with the same balances', () {
    expect(tm.frostAccounts.map((a) => a.no), ad.frostAccounts.map((a) => a.last4));
    for (var i = 0; i < ad.frostAccounts.length; i++) {
      expect(tm.frostAccounts[i].balance, ad.frostAccounts[i].balance.round());
    }
  });

  test('a payment debits the account (with its fee) and shows in History', () {
    final a = tm.frostAccounts.first;
    final before = a.balance;
    FrostLedger.instance.pay(
      account: a.no,
      title: 'Test',
      sub: 'To ••0000',
      amount: 1000,
      type: HType.transfer,
      fee: 10,
    );
    expect(a.balance, before - 1010);
    expect(ad.frostAccounts.first.balance, (before - 1010).toDouble());
    expect(allHistory().first.title, 'Test');
    FrostLedger.instance.reset();
    expect(a.balance, before);
  });

  test('money received credits the account', () {
    final a = tm.frostAccounts[1];
    final before = a.balance;
    FrostLedger.instance.receive(account: a.no, title: 'In', sub: 'x', amount: 500, type: HType.addMoney);
    expect(a.balance, before + 500);
  });
}
