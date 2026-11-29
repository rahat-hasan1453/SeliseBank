import 'package:flutter/foundation.dart';

import '../../brand/brand_config.dart';

/// The signed-in customer's account summary, shared by Home screens and sheets.
class AccountState extends ChangeNotifier {
  AccountState({
    this.name = 'Mariah',
    this.initials = 'AB',
    this.balance = 86000.35,
    this.accountNo = '2901 2230 9621',
    this.simplified = true,
    String? bankBranch,
    this.routingNo = '170261724',
    this.dailyUsed = 12500,
    this.dailyLimit = 50000,
    this.monthlyUsed = 160000,
    this.monthlyLimit = 200000,
    List<({String label, String value})> receiveDetails = const [
      (label: 'Account No', value: '290122309621'),
      (label: 'Account Name', value: 'MARIAH KHATUN'),
      (label: 'Bank Name', value: '{legal}'),
      (label: 'Branch Name', value: 'Head Office'),
      (label: 'District Name', value: 'Dhaka South'),
      (label: 'Routing Number', value: '170272689'),
    ],
  }) : _bankBranch = bankBranch,
       _receiveDetails = receiveDetails;

  final String name;
  final String initials;
  double balance;
  final String accountNo;

  /// Money out (a card re-issue fee).
  void debit(double amount) {
    balance -= amount;
    notifyListeners();
  }

  /// Money coming back (a stopped goal returns your share).
  void credit(double amount) {
    balance += amount;
    notifyListeners();
  }

  /// Simplified (limited KYC) vs Regular account.
  bool simplified;

  // Receive-money details. Placeholders until the account API provides them.
  final String? _bankBranch;
  String get bankBranch => _bankBranch ?? '${Brand.bank} · Gulshan';
  final String routingNo;

  // Transfer limits (৳). Placeholders until the limits API exists.
  final double dailyUsed;
  double dailyLimit;
  final double monthlyUsed;
  double monthlyLimit;

  /// "170 261 724"
  String get routingFormatted => '${routingNo.substring(0, 3)} ${routingNo.substring(3, 6)} ${routingNo.substring(6)}';

  /// "•••• •••• 9621"
  String get maskedNoLong => '•••• •••• $last4';

  /// Details shown under the receive QR, as the bank prints them.
  /// Placeholders until the account API provides them.
  final List<({String label, String value})> _receiveDetails;
  List<({String label, String value})> get receiveDetails => [
    for (final d in _receiveDetails) (label: d.label, value: Brand.fill(d.value)),
  ];

  /// Deep link encoded into the receive QR: account, holder name and bank
  /// (so a Prime NOW scan gives a verified recipient), optionally an amount.
  String payLink({double? amount}) => Uri(
    scheme: 'primenow',
    host: 'pay',
    queryParameters: {
      'ac': accountNo.replaceAll(' ', ''),
      'name': name,
      'bank': '${Brand.bank}',
      if (amount != null && amount > 0) 'amt': amount.toStringAsFixed(0),
    },
  ).toString();

  bool hideBalance = false;

  /// "•••• 9621" — masked account number for display.
  String get maskedNo => '•••• $last4';

  String get last4 => accountNo.replaceAll(' ', '').substring(accountNo.replaceAll(' ', '').length - 4);

  /// The upgrade (Full KYC) went through: Regular, with its limits.
  void upgradeToRegular() {
    simplified = false;
    dailyLimit = 500000;
    monthlyLimit = 2000000;
    notifyListeners();
  }

  void toggleBalance() {
    hideBalance = !hideBalance;
    notifyListeners();
  }
}
