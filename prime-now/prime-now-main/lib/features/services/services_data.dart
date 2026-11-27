import 'package:flutter/foundation.dart';

import '../../design_system/design_system.dart';
import '../savings/savings_data.dart';
import '../savings/savings_products.dart';
import '../../brand/brand_config.dart';

/// Account Services (Settings): monthly interest (off only, with an OTP),
/// four free certificates, and the tax return upload. Mocked end to end
/// until the services API: certificates are built from the app's own data.

/// The four certificates.
enum Cert {
  tax('Tax', 'TAX CERTIFICATE', 'TDS', 'Interest earned and tax deducted, for your return'),
  balance('Balance', 'BALANCE CONFIRMATION CERTIFICATE', 'BAL', 'Your balance right now, on {bank} letterhead'),
  solvency('Solvency', 'SOLVENCY CERTIFICATE', 'SOL', 'The money you hold with us, for a visa or tender'),
  scheme('Scheme', 'FD / DPS CERTIFICATE', 'DPS', 'Everything about one FD or DPS');

  const Cert(this.title, this.document, this.prefix, this._line);

  /// "Tax" (the header reads "Tax Certificate").
  final String title;

  /// What the paper says at the top.
  final String document;

  /// The certificate number's prefix ("TDS-2026-00713").
  final String prefix;

  /// The row's line on Account Services.
  final String _line;
  String get line => Brand.fill(_line);
}

/// An account a certificate can be about: the Transaction Account, or an FD
/// or DPS from My Savings (running or matured, not closed).
class ServiceAccount {
  const ServiceAccount({
    required this.id,
    required this.title,
    required this.line,
    required this.number,
    required this.balance,
    required this.yearInterest,
    this.deposit = false,
    this.opened,
    this.maturity,
    this.maturityValue = 0,
    this.months = 0,
    this.rate = 0,
  });

  final String id;

  /// "Transaction Account", "Fixed DPS · 2105503317846".
  final String title;

  /// "1 year at 9.5% · •• 3317".
  final String line;

  /// "2901 2230 9621", or a plan's 13-digit scheme number.
  final String number;
  final double balance;

  /// Interest earned in a full financial year (mock).
  final double yearInterest;

  /// An FD or DPS (scheme certificates are for these only).
  final bool deposit;
  final DateTime? opened;
  final DateTime? maturity;
  final double maturityValue;
  final int months;
  final double rate;

  String get last4 => number.substring(number.length - 4);

  /// How lists name it: a plan by its scheme number, the account by its last
  /// four digits ("Transaction Account •• 9621").
  String get label => deposit ? title : '$title •• $last4';

  /// "Fixed Deposit •• 3317" (a pinned answer).
  String get short => '$title •• $last4';
}

/// A financial year (July to June).
typedef FinancialYear = ({String id, String label, String range, double share});

/// Bangladesh's tax years, this one first ("2026–27 so far").
List<FinancialYear> financialYears(DateTime today) {
  final start = today.month >= 7 ? today.year : today.year - 1;
  String fy(int y) => '$y–${(y + 1) % 100}';
  // This year so far: the months since July.
  final soFar = ((today.year - start) * 12 + today.month - 7 + 1) / 12;
  return [
    (id: '$start', label: '${fy(start)} so far', range: 'Jul $start – today', share: soFar),
    for (var y = start - 1; y >= start - 3; y--) (id: '$y', label: fy(y), range: 'Jul $y – Jun ${y + 1}', share: 1),
  ];
}

/// Income years a return can be for, and what each line says.
const returnYears = [('2025–26', 'Return due by 30 Nov 2026'), ('2024–25', 'Filed last year')];

/// Where the tax return upload is.
enum ReturnStatus { none, checking, onFile }

/// "18 Oct 2026".
String dayLabel(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

/// "18-10-2026", as the bank prints dates.
String printDate(DateTime d) => '${_two(d.day)}-${_two(d.month)}-${d.year}';

/// "18 Oct 2026, 11:42 AM".
String stamp(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${dayLabel(d)}, $h:${_two(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "৳7,20,000.35" (no decimals when whole).
String tk(num v) => pnTaka(v, decimals: v % 1 != 0).replaceFirst(' ', '');

/// Account Services' state, app-wide: Settings and Savings (its "Upload tax
/// return") share it. The demo sheet switches its cases.
class AccountServices extends ChangeNotifier {
  AccountServices({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  DateTime Function() _clock;
  DateTime get now => _clock();

  /// Tests fix the day.
  set clock(DateTime Function() c) => _clock = c;

  // ── Demo ──

  /// Demo: only the Transaction Account (no FD or DPS).
  bool onlyTransaction = false;

  /// Demo: the bank has the customer's TIN.
  bool tinOnFile = true;

  /// The TIN on the bank's record, or the one typed in the upload.
  String tin = '691800828215';

  // ── Monthly interest (off only) ──

  bool interestOn = true;
  DateTime? interestOffSince;

  // ── Tax return ──

  ReturnStatus returnStatus = ReturnStatus.none;
  String? returnYear;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  void setOnlyTransaction(bool v) => _set(() => onlyTransaction = v);
  void setTinOnFile(bool v) => _set(() => tinOnFile = v);

  /// Demo: interest on, or already off since an earlier date.
  void setInterestCase({required bool on}) => _set(() {
    interestOn = on;
    interestOffSince = on ? null : now.subtract(const Duration(days: 46));
  });

  /// After the OTP: off from today. It can't be turned back on in the app.
  void stopInterest() => _set(() {
    interestOn = false;
    interestOffSince = now;
  });

  /// The upload went in: it's checked by the bank (mock: the profile has a
  /// return from now on, so Savings shows the 10% rate).
  void submitReturn(String year, {String? typedTin}) => _set(() {
    if (typedTin != null) tin = typedTin;
    returnStatus = ReturnStatus.checking;
    returnYear = year;
    taxReturnOnFile = true;
  });

  /// Demo: the bank checked it.
  void verifyReturn() => _set(() => returnStatus = ReturnStatus.onFile);

  /// Tax on interest: 10% with a return on file, 15% without.
  double get taxRate => taxReturnOnFile ? taxWithReturn : taxNoReturn;

  /// "6918 0082 8215".
  String get tinLabel => tin.replaceAllMapped(RegExp(r'(\d{4})(?=\d)'), (m) => '${m[1]} ');

  /// The certificate number, per kind ("SOL-2026-00714").
  String certificateNo(Cert c) => '${c.prefix}-${now.year}-${(713 + c.index).toString().padLeft(5, '0')}';

  /// Every account a certificate can be about.
  List<ServiceAccount> accounts({
    required String transactionNo,
    required double transactionBalance,
    required SavingsBook book,
  }) {
    final digits = transactionNo.replaceAll(' ', '');
    return [
      ServiceAccount(
        id: 'txn',
        title: 'Transaction Account',
        line: 'Savings · •• ${digits.substring(digits.length - 4)}',
        number: transactionNo,
        balance: transactionBalance,
        yearInterest: 6420,
      ),
      if (!onlyTransaction)
        for (final (i, h) in book.active.indexed) _fromHolding(h, i),
    ];
  }
}

ServiceAccount _fromHolding(SavingsHolding h, int i) {
  final last4 = h.id.substring(h.id.length - 4);
  final number = h.id;
  final term = termLabel(h.days);
  final rate = h.rate % 1 == 0 ? h.rate.toStringAsFixed(0) : '${h.rate}';
  final line = h.isFd
      ? '$term at $rate%'
      : h.isFlexi
      ? 'Goal ${tk(h.target ?? 0)}'
      : '${tk(h.monthly ?? 0)} a month';
  return ServiceAccount(
    id: h.id,
    title: h.title,
    line: '$line · •• $last4',
    number: number,
    balance: h.saved,
    yearInterest: h.saved * h.rate / 100,
    deposit: true,
    opened: h.opened,
    maturity: h.maturity,
    maturityValue: h.atEnd,
    months: h.months,
    rate: h.rate,
  );
}

/// The app's Account Services (mock, in memory).
final accountServices = AccountServices();

/// A prepared certificate: the key facts to read on screen, and the paper's
/// rows (label, value) as the bank prints them.
class Certificate {
  const Certificate({required this.cert, required this.number, required this.facts, required this.rows});
  final Cert cert;
  final String number;
  final List<(String, String)> facts;
  final List<(String, String)> rows;

  /// Solvency carries a QR an embassy can scan.
  bool get hasQr => cert == Cert.solvency;

  /// "Solvency_Certificate_SOL-2026-00715.pdf".
  String get fileName => '${cert.title}_Certificate_$number.pdf';
}

/// Builds [cert] from the answers. [accounts]: the one picked (tax, balance,
/// scheme) or every one counted (solvency).
Certificate makeCertificate(
  Cert cert, {
  required AccountServices s,
  required String name,
  required String address,
  required List<ServiceAccount> accounts,
  FinancialYear? year,
}) {
  final now = s.now;
  final number = s.certificateNo(cert);
  final head = [
    ('Print date', printDate(now)),
    ('Certificate no', number),
    ('Account title', name.toUpperCase()),
    ('Address', address),
  ];
  final a = accounts.first;
  switch (cert) {
    case Cert.tax:
      final earned = (a.yearInterest * (year?.share ?? 1)).roundToDouble();
      final tax = (earned * s.taxRate).roundToDouble();
      final pct = '${(s.taxRate * 100).round()}%';
      final tin = s.tinOnFile ? s.tinLabel : null;
      return Certificate(
        cert: cert,
        number: number,
        facts: [
          ('Interest earned', tk(earned)),
          ('Tax deducted', '${tk(tax)} · $pct'),
          ('TIN', tin ?? 'Not on file'),
        ],
        rows: [
          ...head,
          ('Account no', a.number),
          ('Financial year', year?.label.replaceAll(' so far', '') ?? ''),
          ('Interest earned', tk(earned)),
          ('Tax deducted', tk(tax)),
          ('TIN', tin ?? '—'),
        ],
      );
    case Cert.balance:
      return Certificate(
        cert: cert,
        number: number,
        facts: [('Balance', tk(a.balance)), ('As of', stamp(now))],
        rows: [...head, ('Account no', a.number), ('Available balance', tk(a.balance)), ('Balance as of', stamp(now))],
      );
    case Cert.solvency:
      final total = accounts.fold<double>(0, (t, x) => t + x.balance);
      final valid = DateTime(now.year, now.month + 3, now.day);
      return Certificate(
        cert: cert,
        number: number,
        facts: [
          ('Solvency amount', tk(total)),
          ('Accounts counted', '${accounts.length}'),
          ('Valid until', dayLabel(valid)),
        ],
        rows: [
          ...head,
          for (final (i, x) in accounts.indexed)
            (i == 0 ? 'Accounts considered' : '', '${x.title.toUpperCase()} ${x.number}'),
          ('Solvency amount', tk(total)),
          ('Valid until', printDate(valid)),
        ],
      );
    case Cert.scheme:
      return Certificate(
        cert: cert,
        number: number,
        facts: [
          ('Maturity value', tk(a.maturityValue.roundToDouble())),
          ('Matures on', dayLabel(a.maturity!)),
          ('Paid in so far', tk(a.balance)),
        ],
        rows: [
          ...head,
          ('Account no', a.number),
          ('Date of opening', dayLabel(a.opened!)),
          ('Maturity date', dayLabel(a.maturity!)),
          ('Term', '${a.months} months'),
          ('Interest rate', '${a.rate % 1 == 0 ? a.rate.toStringAsFixed(0) : a.rate}% a year'),
          ('Total deposited', tk(a.balance)),
          ('Maturity value', tk(a.maturityValue.roundToDouble())),
        ],
      );
  }
}
