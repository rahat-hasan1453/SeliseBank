/// Account details, the content: from the PrimeNOW UX Figma ("My Account").
/// One entry per account on Home's balance pager, in the same order (demo
/// data until the bank's records are wired in).
library;

import '../../history/frost_ledger.dart';

/// Deposits and expenses over a period (the spending summary).
typedef FrostFlow = ({double deposit, double expense, String period});

class FrostAccount {
  const FrostAccount({
    required this.name,
    required this.number,
    required double balance,
    required this.holding,
    required this.holder,
    required this.mode,
    required this.opened,
    required this.monthly,
    required this.yearly,
    this.primary = false,
    this.card,
    this.branch = 'Head Office',
    this.routing = '080273874',
    this.swift = 'SELBBDDH',
    this.status = 'Active',
  }) : _seed = balance;

  /// "Smart Savers".
  final String name;

  /// The whole number, 13 digits.
  final String number;
  final double _seed;

  /// Live: the seeded balance and everything the ledger booked since.
  double get seed => _seed;

  double get balance => FrostLedger.instance.adjust(last4, _seed);

  /// Held for pending payments, not spendable yet.
  final double holding;
  final String holder;

  /// "Single" or "Joint".
  final String mode;
  final String opened;
  final String branch;
  final String routing;
  final String swift;
  final String status;

  /// Salary and transfers land here first.
  final bool primary;

  /// Index into the card store of the card drawing on this account, if any.
  final int? card;

  final FrostFlow monthly;
  final FrostFlow yearly;

  String get last4 => number.substring(number.length - 4);

  /// "131 102 354 4135": threes, then the last four the app shows
  /// everywhere ("•• 4135") kept whole.
  String get grouped {
    final head = number.substring(0, number.length - 4);
    return [
      for (var i = 0; i < head.length; i += 3) head.substring(i, i + 3 > head.length ? head.length : i + 3),
      last4,
    ].join(' ');
  }
}

const frostAccounts = [
  FrostAccount(
    name: 'Smart Savers',
    number: '1311023544135',
    balance: 970800,
    holding: 12500,
    holder: 'Mariah Khatun',
    mode: 'Single',
    opened: '12 Mar 2021',
    primary: true,
    card: 0,
    monthly: (deposit: 125000, expense: 50000, period: 'November'),
    yearly: (deposit: 1480000, expense: 612000, period: '2026'),
  ),
  FrostAccount(
    name: 'Current',
    number: '1311023542290',
    balance: 125430,
    holding: 0,
    holder: 'Mariah Khatun & Rahim Rahman',
    mode: 'Joint',
    opened: '04 Jan 2023',
    monthly: (deposit: 88000, expense: 61200, period: 'November'),
    yearly: (deposit: 910000, expense: 702400, period: '2026'),
  ),
  FrostAccount(
    name: 'Salary',
    number: '1311023547781',
    balance: 48210,
    holding: 0,
    holder: 'Mariah Khatun',
    mode: 'Single',
    opened: '20 Aug 2024',
    monthly: (deposit: 95000, expense: 46790, period: 'November'),
    yearly: (deposit: 1140000, expense: 1091790, period: '2026'),
  ),
];
