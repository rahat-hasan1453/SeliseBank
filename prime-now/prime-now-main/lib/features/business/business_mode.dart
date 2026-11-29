import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../contacts/benny_book.dart';
import 'business_ui.dart' show BusinessMotif;
import '../contacts/contacts_data.dart';
import '../sme/sme_data.dart';
import '../transactions/data/transactions.dart';
import '../transfer/transfer_data.dart';
import '../upcoming/upcoming_data.dart';
import '../../brand/brand_config.dart';

/// Business mode (SME): one business per person. Once it's open, the whole
/// app runs on the business account, with its own Home, data and look.
/// Personal mode is the app as it always was.
enum AppMode { personal, business }

/// The mode the app is in. Never saved: the app always opens personal.
final appMode = ValueNotifier<AppMode>(AppMode.personal)..addListener(_rename);

/// Business names: My QR is Merchant QR ("Merchant" in the Dock), and
/// Wealth Management is Business Overview ("Overview" as an icon).
void _rename() => appNames = appMode.value == AppMode.business
    ? const {
        PNApp.myQr: (label: 'Merchant QR', short: 'Merchant'),
        PNApp.expenditure: (label: 'Business Overview', short: 'Overview'),
      }
    : const {};

/// Every module asks this to pick its account, data and look.
bool get inBusiness => appMode.value == AppMode.business;

/// The person's one business: its opening, its SME mPIN, its account.
final smeBook = Sme();

/// Demo: where the business is ([sme], the app's by default), and whether
/// its account has activity yet.
void setBusinessDemo(SmeDemo d, {Sme? sme}) {
  (sme ?? smeBook).setDemo(d);
  businessData.active = d != SmeDemo.justOpened;
}

/// The business, once its account is open (null before).
SmeBusiness? get openBusiness {
  final b = smeBook.current;
  return b != null && b.status == SmeStatus.open ? b : null;
}

/// The business's name wherever business mode shows it.
String get businessName => smeBook.current?.name ?? 'Your business';

/// The business account's last four digits.
String get businessLast4 => smeBook.current?.last4 ?? '';

/// "Rahman Traders · 2901 2230 4471" as Prime NOW's own accounts read.
String get businessAccountNo => smeBook.current?.accountNo ?? '';

/// The owner's personal account, as business mode shows it.
const personalOwner = 'Mariah Khatun';
const personalAccountNo = '2901 2230 9621';
const personalLast4 = '9621';

// ── The look ──

/// The one business look: Mono's steel ground with a single azure glow in
/// the top-right corner. No skins; the glow is the only colour.
const businessGlow = Color(0xFF3C7BF0);

const _hi = Color(0xFF26323E);
const _mid = Color(0xFF121920);
const _base = Color(0xFF0A0F14);

final businessLook = PNSkinColors(
  heroBase: _base,
  heroGradient: const LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [_hi, _mid, _base],
    stops: [0, .5, 1],
  ),
  heroOverlay: RadialGradient(
    center: const Alignment(1, -1),
    radius: .75,
    colors: [businessGlow.withValues(alpha: .42), businessGlow.withValues(alpha: 0)],
    stops: const [0, .7],
  ),
  greenGlow: 0,
  canvas: _base,
  bodyGradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [_base.withValues(alpha: 0), Color.lerp(_mid, _base, .5)!, _base],
    stops: const [0, .1, 1],
  ),
  bottomFade: RadialGradient(
    center: Alignment.bottomCenter,
    radius: 1.1,
    colors: [_base.withValues(alpha: .95), _base.withValues(alpha: .55), _base.withValues(alpha: 0)],
    stops: const [0, .45, 1],
  ),
  sheetFill: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color.lerp(_mid, Colors.black, .1)!.withValues(alpha: .88), _base.withValues(alpha: .85)],
    stops: const [0, .25],
  ),
  menuFill: _mid.withValues(alpha: .88),
  cta: const Color(0xFFF2F2F0),
  ctaSoft: const Color(0xFFFFFFFF),
  ctaShadow: const Color(0x33000000),
  ctaInk: const Color(0xFF111111),
  accent: Color.lerp(businessGlow, _hi, .4)!,
  glow: businessGlow,
  liquidOpacity: .7,
  // Today's card, in Blue.
  cardBase: PNSkins.blue.cardBase,
  cardSwoosh: PNSkins.blue.cardSwoosh,
  swatch: const LinearGradient(colors: [_hi, _base]),
  flowMotif: const BusinessMotif(),
);

/// The business look as a theme: Transparent, or Colorful's coloured glyphs.
ThemeData businessTheme({required bool colorful}) => PNTheme.custom(businessLook, colorful: colorful);

// ── The business's own data ──

/// What a business Benny is to the business, chosen when it's saved.
const businessRoles = ['Supplier', 'Customer', 'Salary', 'Shop rent', 'Other'];

/// The business's money and people. A business that has just opened has
/// none; "with activity" has suppliers, staff, rent and collections.
class BusinessData extends ChangeNotifier {
  BusinessData({bool active = true}) : _active = active {
    // ignore: prefer_initializing_formals
    _build();
  }

  bool _active;
  bool get active => _active;

  set active(bool v) {
    if (v == _active) return;
    _active = v;
    _build();
    notifyListeners();
  }

  late BennyBook bennys;
  late UpcomingBook upcoming;

  void _build() {
    bennys = BennyBook(contacts: _active ? businessContacts() : [], historyOf: businessTransactions);
    upcoming = UpcomingBook(seeds: _active ? businessSchedules : (_) => const [])
      ..from = '${Brand.app} ••${businessLast4.isEmpty ? '4471' : businessLast4}';
  }

  /// Transfer's favourites: the starred Bennys with an account.
  List<Favorite> get favorites => [
    for (final c in bennys.contacts)
      if (c.favourite && c.accounts.isNotEmpty)
        Favorite(
          name: c.name,
          account: c.accounts.first.number,
          bank: c.accounts.first.title,
          color: c.color,
          lastAmount: 0,
        ),
  ];

  /// Transfer's Recent: who the business paid lately.
  List<Favorite> get recent => _active ? businessRecent : const [];

  /// Today's Merchant QR payments, newest first: when and how much.
  List<({DateTime at, int amount})> collectionsToday([DateTime? now]) {
    if (!_active) return const [];
    final n = now ?? DateTime.now();
    return [
      for (final (i, a) in _todayAmounts.indexed)
        // The newest 4 minutes ago, then one every 17 minutes back (never before 8 AM).
        (at: _notBefore8(n, n.subtract(Duration(minutes: 4 + i * 17))), amount: a),
    ];
  }

  static DateTime _notBefore8(DateTime day, DateTime at) {
    final eight = DateTime(day.year, day.month, day.day, 8);
    return at.isBefore(eight) ? eight : at;
  }

  static const _todayAmounts = [
    1250,
    3400,
    860,
    450,
    1200,
    300,
    980,
    520,
    1500,
    240,
    760,
    1100,
    380,
    650,
    900,
    420,
    700,
    350,
    1150,
    280,
    560,
    410,
    90,
  ];

  /// Collections today (Merchant QR): the amount, the count and the minutes
  /// since the last one, and today's bars (oldest to newest, 12 slots).
  ({int amount, int count, int minutesAgo, List<double> bars}) get collections {
    final today = collectionsToday();
    if (today.isEmpty) return (amount: 0, count: 0, minutesAgo: 0, bars: List.filled(12, .06));
    final total = today.fold(0, (s, p) => s + p.amount);
    final slots = List.filled(12, 0.0);
    for (final (i, p) in today.reversed.indexed) {
      slots[(i * 12 ~/ today.length).clamp(0, 11)] += p.amount;
    }
    final top = slots.reduce((a, b) => a > b ? a : b);
    return (
      amount: total,
      count: today.length,
      minutesAgo: DateTime.now().difference(today.first.at).inMinutes,
      bars: [for (final v in slots) (v / top).clamp(.08, 1.0)],
    );
  }

  /// The business account's balance.
  double get balance => _active ? 246380.50 : 0;
}

/// The business's data (one business per person).
final businessData = BusinessData();

/// The business's Bennys: suppliers, staff, rent, customers. Nobody from
/// personal.
List<Contact> businessContacts() => [
  Contact(
    id: 101,
    name: 'Meghna Rice Mills',
    phone: '01711223344',
    color: contactPastels[3],
    favourite: true,
    role: 'Supplier',
    accounts: const [
      ContactAccount(
        kind: AccountKind.bank,
        title: 'Dutch-Bangla Bank',
        number: '20501020556677',
        branch: 'Narayanganj',
      ),
    ],
  ),
  Contact(
    id: 102,
    name: 'Karim Wholesale',
    phone: '01819445566',
    color: contactPastels[0],
    favourite: true,
    role: 'Supplier',
    accounts: const [
      ContactAccount(kind: AccountKind.bank, title: 'City Bank', number: '10470012556677', branch: 'Moulvibazar'),
    ],
  ),
  Contact(
    id: 103,
    name: 'Sohel Ahmed',
    phone: '01912889900',
    color: contactPastels[2],
    favourite: true,
    role: 'Salary',
    accounts: const [ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01912889900')],
  ),
  Contact(
    id: 104,
    name: 'Haque Properties',
    phone: '01713002200',
    color: contactPastels[4],
    favourite: true,
    role: 'Shop rent',
    accounts: const [
      ContactAccount(kind: AccountKind.bank, title: 'City Bank', number: '10470012998811', branch: 'Gulshan'),
    ],
  ),
  Contact(
    id: 105,
    name: 'Rina Packaging Ltd',
    phone: '01715667788',
    color: contactPastels[1],
    role: 'Supplier',
    accounts: const [
      ContactAccount(kind: AccountKind.prime, title: ownBank, number: '29012230118822', holder: 'RINA PACKAGING LTD'),
    ],
  ),
  Contact(
    id: 106,
    name: 'Jamal Uddin',
    phone: '01611334455',
    color: contactPastels[2],
    role: 'Salary',
    accounts: const [ContactAccount(kind: AccountKind.wallet, title: nagad, number: '01611334455')],
  ),
  Contact(
    id: 107,
    name: 'Daraz Seller Centre',
    phone: '01700000000',
    color: contactPastels[3],
    role: 'Customer',
    accounts: const [
      ContactAccount(kind: AccountKind.bank, title: 'Eastern Bank', number: '104106009988', branch: 'Gulshan'),
    ],
  ),
];

const businessRecent = [
  Favorite(
    name: 'Meghna Rice Mills',
    account: '20501020556677',
    bank: 'Dutch-Bangla Bank',
    color: Color(0xFFFFD59E),
    lastAmount: 84500,
    daysAgo: 1,
  ),
  Favorite(
    name: 'Sohel Ahmed',
    account: '01912889900',
    bank: bkash,
    color: Color(0xFF9EE6C4),
    lastAmount: 18000,
    daysAgo: 3,
  ),
  Favorite(
    name: 'Haque Properties',
    account: '10470012998811',
    bank: 'City Bank',
    color: Color(0xFF9ED8FF),
    lastAmount: 35000,
    daysAgo: 12,
  ),
  Favorite(
    name: 'Karim Wholesale',
    account: '10470012556677',
    bank: 'City Bank',
    color: Color(0xFFB9A7FF),
    lastAmount: 48000,
    daysAgo: 15,
  ),
];

/// "You" in business mode: the owner's personal account.
const personalTarget = Favorite(
  name: '$personalOwner · Personal',
  account: '290122309621',
  bank: primeNow,
  color: Color(0xFFB9E894),
  lastAmount: 0,
);

/// "You" in personal mode, once there's a business: its account.
Favorite get businessTarget => Favorite(
  name: '$businessName · Business',
  account: businessAccountNo.replaceAll(' ', ''),
  bank: primeNow,
  color: const Color(0xFF9ED8FF),
  lastAmount: 0,
);

/// The business account's history: collections in, suppliers, salaries and
/// rent out.
List<Txn> businessTransactions([DateTime? now]) {
  if (!businessData.active) return const [];
  final n = now ?? DateTime.now();
  DateTime at(int days, int h, int m) => DateTime(n.year, n.month, n.day + days, h, m);
  Txn qr(int days, int h, int m, double amount, String ref) => Txn(
    name: 'Merchant QR',
    channel: 'Collection',
    shortId: 'QR …$businessLast4',
    fullId: businessAccountNo.replaceAll(' ', ''),
    logo: TxnLogo.prime,
    amount: amount,
    credit: true,
    at: at(days, h, m),
    category: TxnCategory.addMoney,
    ref: ref,
    remarks: 'Customer payment',
  );
  return [
    Txn(
      name: 'HAQUE PROPERTIES',
      channel: 'Transfer',
      shortId: 'A/C …8811',
      fullId: '10470012998811',
      logo: TxnLogo.bank,
      amount: 35000,
      credit: false,
      at: at(1, 10, 0),
      category: TxnCategory.transfer,
      ref: 'FT2611140SRNT',
      remarks: 'Shop rent',
      status: TxnStatus.scheduled,
      scheduledPayment: true,
    ),
    for (final (i, p) in businessData.collectionsToday(n).indexed)
      Txn(
        name: 'Merchant QR',
        channel: 'Collection',
        shortId: 'QR …$businessLast4',
        fullId: businessAccountNo.replaceAll(' ', ''),
        logo: TxnLogo.prime,
        amount: p.amount.toDouble(),
        credit: true,
        at: p.at,
        category: TxnCategory.addMoney,
        ref: 'QR${p.at.millisecondsSinceEpoch ~/ 1000}$i',
        remarks: 'Customer payment',
      ),
    Txn(
      name: 'MEGHNA RICE MILLS',
      channel: 'Transfer',
      shortId: 'A/C …6677',
      fullId: '20501020556677',
      logo: TxnLogo.bank,
      amount: 84500,
      credit: false,
      at: at(-1, 12, 20),
      category: TxnCategory.transfer,
      ref: 'FT2611130MRM1',
      remarks: 'Rice, 40 sacks',
    ),
    qr(-1, 18, 30, 5200, 'QR2611131830'),
    Txn(
      name: 'SOHEL AHMED',
      channel: 'bKash',
      shortId: '019…9900',
      fullId: '01912889900',
      logo: TxnLogo.bkash,
      amount: 18000,
      credit: false,
      at: at(-3, 9, 0),
      category: TxnCategory.transfer,
      ref: 'BK2611110SA01',
      remarks: 'Salary',
    ),
    Txn(
      name: 'DARAZ SELLER CENTRE',
      channel: 'Transfer',
      shortId: 'A/C …9988',
      fullId: '104106009988',
      logo: TxnLogo.bank,
      amount: 42300,
      credit: true,
      at: at(-4, 16, 0),
      category: TxnCategory.transfer,
      ref: 'FT2611100DSC4',
      remarks: 'October payout',
    ),
    Txn(
      name: 'HAQUE PROPERTIES',
      channel: 'Transfer',
      shortId: 'A/C …8811',
      fullId: '10470012998811',
      logo: TxnLogo.bank,
      amount: 35000,
      credit: false,
      at: at(-12, 10, 0),
      category: TxnCategory.transfer,
      ref: 'FT2611020SRNT',
      remarks: 'Shop rent',
      scheduledPayment: true,
    ),
    Txn(
      name: 'KARIM WHOLESALE',
      channel: 'Transfer',
      shortId: 'A/C …6677',
      fullId: '10470012556677',
      logo: TxnLogo.bank,
      amount: 48000,
      credit: false,
      at: at(-15, 13, 15),
      category: TxnCategory.transfer,
      ref: 'FT2610300KW02',
      remarks: 'Spices',
    ),
  ];
}

/// The business's scheduled payments: rent, a supplier, salaries.
List<ScheduledPayment> businessSchedules(DateTime Function(int y, int m, int d) d) {
  // [d] dates are around 22 Oct 2026 and move with today; these sit just
  // ahead of it: rent tomorrow, a supplier on the next Monday.
  final t = d(2026, 10, 22);
  final toMonday = (8 - t.weekday) % 7;
  final monday = DateTime(t.year, t.month, t.day + (toMonday == 0 ? 7 : toMonday));
  return [
    ScheduledPayment(
      id: 'biz-rent',
      kind: PayKind.transfer,
      name: 'Shop rent',
      sub: 'Haque Properties · City Bank ••8811',
      initials: 'HP',
      color: const Color(0xFF9ED8FF),
      amount: 35000,
      repeat: Repeat.monthly,
      start: DateTime(t.year, t.month, t.day + 1),
      hour: 10,
      minute: 0,
      note: 'Shop rent',
      account: '10470012998811',
      bank: 'City Bank',
      seed: true,
    ),
    ScheduledPayment(
      id: 'biz-karim',
      kind: PayKind.transfer,
      name: 'Karim Wholesale',
      sub: 'City Bank · A/C ••6677',
      initials: 'KW',
      color: const Color(0xFFB9A7FF),
      amount: 48000,
      start: monday,
      hour: 11,
      minute: 0,
      note: 'Spices',
      account: '10470012556677',
      bank: 'City Bank',
      speed: 'Instant · NPSB',
      charge: 10,
      seed: true,
    ),
    ScheduledPayment(
      id: 'biz-sohel',
      kind: PayKind.transfer,
      name: 'Sohel Ahmed',
      sub: 'bKash · 019•• •••900',
      initials: 'SA',
      color: const Color(0xFF9EE6C4),
      amount: 18000,
      repeat: Repeat.monthly,
      start: DateTime(t.year, t.month, t.day + 18),
      hour: 9,
      minute: 0,
      note: 'Salary',
      account: '01912889900',
      bank: bkash,
      seed: true,
    ),
  ];
}
