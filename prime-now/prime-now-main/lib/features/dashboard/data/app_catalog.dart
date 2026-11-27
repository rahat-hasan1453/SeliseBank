import '../../../design_system/design_system.dart';
import '../../../brand/brand_config.dart';

/// A label/value pair shown on widgets ("Exp." ৳ 10,690.00).
typedef AppKv = ({String label, String value, PNTone tone});

/// Widget copy for each app, from the LG2 prototype catalogue.
class AppContent {
  const AppContent({
    required this.t1,
    required this.t2,
    required this.title,
    required this.sub,
    required this.actions,
    this.kv = const [],
    this.art = false,
    this.bar = false,
  });

  /// Title split: plain word(s) + green accent word.
  final String t1;
  final String t2;
  final String title;
  final String sub;
  final List<String> actions;
  final List<AppKv> kv;

  /// Medium size shows the illustration instead of icon + figures.
  final bool art;
  final bool bar;
}

const appCatalog = <PNApp, AppContent>{
  PNApp.scan: AppContent(
    t1: 'Scan',
    t2: ' & Pay',
    title: 'Scan',
    sub: 'Scan any Bangla QR or $kBrandApp QR',
    actions: ['Scan QR', 'My QR'],
  ),
  PNApp.myQr: AppContent(
    t1: 'My',
    t2: ' QR',
    title: 'My QR',
    sub: 'Get paid: show or share your QR',
    actions: ['Show my QR'],
  ),
  PNApp.collections: AppContent(
    t1: 'Collections',
    t2: ' today',
    title: 'Collections today',
    sub: 'What came in by Merchant QR today',
    actions: ['Show QR'],
  ),
  PNApp.transfer: AppContent(
    t1: 'Transfer',
    t2: ' Money',
    title: 'Transfer',
    sub: 'Send to any bank, card or wallet instantly',
    actions: ['Send Money', 'Quick Transfer'],
  ),
  PNApp.pay: AppContent(
    t1: 'Pay',
    t2: ' Bills',
    title: 'Pay',
    sub: 'Electricity, gas, internet & more',
    actions: ['Pay a bill', 'Scheduled'],
  ),
  PNApp.topup: AppContent(
    t1: 'Top',
    t2: ' Up',
    title: 'Top Up',
    sub: 'Recharge any number instantly',
    actions: ['Top up', 'Recent'],
  ),
  PNApp.addmoney: AppContent(
    t1: 'Add',
    t2: ' Money',
    title: 'Add Money',
    sub: 'Add funds whenever you need',
    actions: ['Add money', 'Saved cards'],
  ),
  PNApp.statement: AppContent(
    t1: 'Account',
    t2: ' Statement',
    title: 'Statement',
    sub: 'Download or share any period',
    actions: ['Download', 'Share'],
  ),
  PNApp.contacts: AppContent(
    t1: 'My',
    t2: ' Bennys',
    title: 'My Bennys',
    sub: 'People you pay on $kBrandApp',
    actions: ['Add a Benny', 'View all'],
  ),
  PNApp.settings: AppContent(
    t1: 'App',
    t2: ' Settings',
    title: 'Settings',
    sub: 'Security, language and theme',
    actions: ['Open settings'],
  ),
  PNApp.expenditure: AppContent(
    t1: 'Wealth',
    t2: ' Management',
    title: 'Wealth Management',
    sub: 'Where your money went, and how you’re doing.',
    actions: [],
  ),
  PNApp.upcoming: AppContent(
    t1: 'Upcoming',
    t2: ' Payment',
    title: 'Upcoming Payment',
    sub: 'No dues yet. Your monthly payable will appear here.',
    art: true,
    bar: true,
    kv: [(label: 'To Pay this month', value: '৳ 10,690.00', tone: PNTone.income)],
    actions: ['Pay now', 'View all'],
  ),
  PNApp.transactions: AppContent(
    t1: 'Recent',
    t2: ' Transactions',
    title: 'Recent Transactions',
    sub: 'Payment via A/C ▪ ▪ 0528 · 24 May, 03:30',
    kv: [
      (label: 'Transfer', value: 'City Bank . . . 0512', tone: PNTone.expense),
      (label: 'Amount', value: '৳ 125,000', tone: PNTone.muted),
    ],
    actions: ['View all', 'Statement'],
  ),
  PNApp.savings: AppContent(
    t1: 'Grow Your',
    t2: ' Money',
    title: 'See your money grow here',
    sub: 'Earn higher returns with secure digital savings.',
    actions: ['Start a Deposit'],
  ),
  PNApp.loan: AppContent(
    t1: 'Hishabee',
    t2: ' Loan',
    title: 'Loan',
    sub: 'Pay suppliers now, repay later',
    actions: ['Get a loan'],
  ),
  // The two loan products. What they do isn't designed yet: each only has
  // its name, its icon and a neutral line.
  PNApp.nowadvance: AppContent(
    t1: 'NOW',
    t2: ' Advance',
    title: 'NOW Advance',
    sub: 'A loan product from $kBrandApp.',
    actions: [],
  ),
  PNApp.wegrow: AppContent(t1: 'We', t2: 'Grow', title: 'WeGrow', sub: 'A loan product from $kBrandApp.', actions: []),
  PNApp.support: AppContent(
    t1: 'Feedback',
    t2: ' & Support',
    title: 'Feedback & Support',
    sub: 'Share feedback, raise a complaint, see what you sent',
    actions: ['Share feedback', 'Raise a complaint'],
  ),
  PNApp.circle: AppContent(
    t1: 'Split',
    t2: ' NOW',
    title: 'Split NOW',
    sub: '+12',
    kv: [
      (label: 'Coming In', value: '৳ 5,200', tone: PNTone.positive),
      (label: 'Going Out', value: '৳ 1,400', tone: PNTone.expense),
    ],
    actions: ['New Request', 'Connect'],
  ),
  PNApp.family: AppContent(
    t1: '',
    t2: 'Family',
    title: 'Family',
    sub: 'Your children’s tasks, goals and limits',
    actions: [],
  ),
  PNApp.business: AppContent(
    t1: '',
    t2: 'Business',
    title: 'Business',
    sub: 'Bank for your small business',
    actions: [],
  ),
  PNApp.appnow: AppContent(
    t1: 'App',
    t2: ' NOW',
    title: 'All Apps',
    sub: 'Every $kBrandApp app in one place',
    actions: ['Browse apps'],
  ),
};

extension AppContentX on PNApp {
  AppContent get content => appCatalog[this]!;
}
