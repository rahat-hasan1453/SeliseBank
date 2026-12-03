import 'package:flutter/cupertino.dart'
    show
        CupertinoActionSheet,
        CupertinoActionSheetAction,
        CupertinoColors,
        CupertinoPageRoute,
        CupertinoTheme,
        CupertinoThemeData,
        showCupertinoModalPopup;
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../app_scope.dart';
import '../../design_system/design_system.dart';
import '../home/home_background.dart';
import '../account/account_sheet.dart';
import '../account/account_state.dart';
import '../settings/profile_screen.dart' show ProfilePhoto, changeProfilePhoto, openMyProfile;
import '../settings/settings_data.dart';
import '../feedback/feedback_data.dart';
import '../feedback/feedback_screen.dart' show openFeedback, openSubmission;
import '../loan/loan_data.dart';
import '../loan/loan_screen.dart' show LoanStart, openLoan, openLoanDetail;
import '../loan/loan_widget.dart' show LoanAction;
import '../circle/circle_screen.dart' show openMyCircle;
import '../nominees/nominee_screen.dart' show openNomineeManagement;
import '../settings/settings_screen.dart';
import '../settings/settings_widget.dart' show SettingsAction;
import '../onboarding/onboarding_ui.dart' show ChoiceList, ObPage;
import '../upgrade/upgrade_data.dart';
import '../upgrade/upgrade_screen.dart';
import '../card/card_flows.dart';
import '../sme/sme_data.dart' show SmeDemo;
import '../sme/sme_screen.dart';
import '../family/family_data.dart' show FamilyState, Kid;
import '../family/family_screen.dart';
import '../family/family_ui.dart' show FamilyHost;
import '../card/card_pocket.dart';
import '../card/card_state.dart';
import '../transactions/data/transactions.dart' show TxnPeriod;
import '../transactions/transactions_sheet.dart';
import 'dashboard_assets.dart';
import '../business/business_mode.dart';
import '../business/business_shell.dart';
import '../business/business_ui.dart';
import 'widgets/business_top.dart';
import 'widgets/upgrade_capsule.dart';
import '../addmoney/add_money_data.dart' show MoneySource;
import '../addmoney/add_money_screen.dart';
import '../advance/advance_screen.dart';
import '../contacts/benny_book.dart';
import '../contacts/contacts_data.dart' show Contact;
import '../buddy/buddy_data.dart';
import '../buddy/buddy_screen.dart' show openNowBuddy;
import '../contacts/contacts_data.dart' show mockContacts;
import '../contacts/contacts_screen.dart';
import '../bills/bill_pay_screen.dart';
import '../bills/bill_data.dart' show BillCategory, MockBillDirectory;
import '../bills/paybills_status.dart';
import '../savings/my_savings_screen.dart';
import '../savings/savings_data.dart';
import '../topup/topup_data.dart' show TopUpPerson, Pack, mockPackById, mockTopUpRecent;
import '../topup/topup_history.dart';
import '../topup/topup_screen.dart';
import '../topup/topup_widget.dart' show personFor;
import '../upcoming/upcoming_data.dart';
import '../upcoming/upcoming_screen.dart' show OpenAdd, openUpcomingPayments;
import '../transfer/recent_recipients.dart';
import '../transfer/transfer_data.dart';
import '../transfer/transfer_screen.dart';
import 'data/app_catalog.dart';
import 'data/home_controller.dart';
import 'data/latest_release.dart';
import 'data/home_data_state.dart';
import '../wealth/wealth_screen.dart' show WealthScreen;
import 'data/home_store.dart';
import 'overlays/folder_overlay.dart';
import 'overlays/home_menu.dart';
import 'overlays/widget_sheets.dart';
import 'widgets/dashboard_top.dart';
import 'overlays/app_now_overlay.dart';
import 'overlays/expenditure_sheet.dart';
import 'widgets/home_grid.dart';
import 'widgets/home_tiles.dart';
import 'widgets/onboarding_header.dart';
import 'demo_examples.dart';
import '../../brand/brand_config.dart';
import '../../brand/feature_flags.dart';

/// Prime NOW Dashboard — Figma "PrimeNOW-UX-Central-File" › dark (3555:53170).
///
/// The top (bar, card peek, balance, quick actions) follows the 390-wide Figma
/// frame; vertical positions are offset by the device's top inset (Figma's
/// status bar is 60px). Below it sits the customisable widget grid with iOS
/// Home Screen behaviour (resize, edit, remove, folders) and an iOS-style Dock.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.account,
    this.card,
    this.onOpenApp,
    this.homeStore,
    this.stage = HomeStage.returning,
    this.onboarding = OnboardingStage.none,
    this.onLogoHold,
    this.onLogout,
    this.onOpenAccount,
    this.onResume,
    this.onStartOver,
    this.onOrderCard,
    this.configure,
    this.devPreview = true,
    this.savings,
    this.upgradeProfile = const UpgradeProfile(),
    this.settingsProfile = const SettingsProfile(),
    this.feedback,
    this.loans,
    this.onBiometric,
    this.onUsername,
    this.onProfile,
    this.onPersonal,
  });

  /// Business mode: this is the business Home, and "⇄ Personal" calls it.
  /// Null: the personal Home.
  final VoidCallback? onPersonal;

  /// Who Settings shows (from onboarding, or the bank's record).
  final SettingsProfile settingsProfile;

  /// Login and Security changed Face ID / Touch ID or the username: the
  /// login (its greeting, the username it expects) follows.
  final ValueChanged<Biometric?>? onBiometric;
  final ValueChanged<String>? onUsername;

  /// My Profile's changes, kept for the next Home.
  final ValueChanged<SettingsState>? onProfile;

  /// The customer's submissions (Feedback & Support). Defaults to the app's.
  final FeedbackBook? feedback;

  /// The customer's loans (Loan). Defaults to the app's.
  final LoanBook? loans;

  /// Who would upgrade to Regular, and what's already known (from onboarding).
  final UpgradeProfile upgradeProfile;

  /// Onboarding's flows, in place of this screen's placeholders: opening the
  /// account, resuming it, starting over (asks first), ordering the card.
  final VoidCallback? onOpenAccount;
  final VoidCallback? onResume;
  final VoidCallback? onStartOver;
  final VoidCallback? onOrderCard;

  /// Sets what the customer has (from onboarding) once Home is built.
  final ValueSetter<HomeDataState>? configure;

  /// Profile's "Preview Home (dev)" in debug builds. Off when the onboarding
  /// demo's Demo sheet does the previews.
  final bool devPreview;

  final AccountState? account;
  final CardController? card;

  /// The customer's savings. Defaults to the app's [savingsBook].
  final SavingsBook? savings;

  /// Where the customer is: a brand-new account shows each widget's empty
  /// state and Getting started. Previews switch it from Profile in debug builds.
  final HomeStage stage;

  /// Before the account is open (until onboarding lands, a preview).
  final OnboardingStage onboarding;

  /// Where Home is saved. Defaults to the device (shared preferences).
  final HomeStore? homeStore;

  /// Routes into a flow (Transfer, Pay, Add Money…). Defaults to a toast.
  final void Function(BuildContext context, PNApp app, String? action)? onOpenApp;

  /// Press and hold the logo: the onboarding demo's restart. Null: the logo
  /// takes no touches, as before.
  final VoidCallback? onLogoHold;

  /// Log out (Profile), after it's confirmed. Null: a toast, as before.
  final VoidCallback? onLogout;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with TickerProviderStateMixin {
  /// The business Home (business mode).
  bool get _biz => widget.onPersonal != null;

  late final AccountState _account =
      widget.account ??
      (_biz
          ? _businessAccount()
          : _latest
          // Latest release: Mariah, as in Returning, on a Regular account.
          ? latestAccount
          : AccountState());
  late final CardController _card =
      widget.card ??
      (_biz
          // The business card isn't issued automatically: "Get your free debit card" until it is.
          ? CardController(
              status: businessData.active ? CardStatus.active : CardStatus.none,
              number: '5293 6051 0177 4471',
            )
          : CardController());
  late final SavingsBook _savings = widget.savings ?? savingsBook;
  /// Whose money moves in the flows: Latest release's customer, else the
  /// demo's (Mariah).
  String get _fromName => _latest ? latestName : 'Mariah Khatun';

  /// The Demo sheet's Latest release Home (never business).
  bool get _latest => !_biz && widget.stage == HomeStage.latest;

  late final _home = HomeController(
    store:
        widget.homeStore ??
        PrefsHomeStore(
          key: _biz
              ? PrefsHomeStore.business
              : _latest
              ? PrefsHomeStore.latest
              : PrefsHomeStore.personal,
        ),
    business: _biz,
    latest: _latest,
  );
  // A returning customer keeps the card it was given; previews set it too.
  late final _data = _biz
      ? _businessData()
      : widget.stage == HomeStage.returning || widget.stage == HomeStage.latest
      ? HomeDataState(card: _card)
      : (HomeDataState(card: _card)..apply(widget.stage));

  /// The business account (no Simplified or Regular: business has a limit,
  /// not KYC levels).
  AccountState _businessAccount() => AccountState(
    name: businessName,
    initials: initialsOf(businessName),
    balance: businessData.balance,
    accountNo: businessAccountNo,
    simplified: false,
    dailyUsed: businessData.active ? 84500 : 0,
    dailyLimit: 1000000,
    monthlyUsed: businessData.active ? 410000 : 0,
    monthlyLimit: 5000000,
    receiveDetails: [
      (label: 'Account No', value: businessAccountNo.replaceAll(' ', '')),
      (label: 'Account Name', value: businessName.toUpperCase()),
      (label: 'Bank Name', value: '${Brand.legal}'),
      (label: 'Branch Name', value: 'Moulvibazar'),
      (label: 'District Name', value: 'Dhaka South'),
      (label: 'Routing Number', value: '170272689'),
    ],
  );

  /// A business that has just opened: every widget's empty state, and no
  /// Getting started (that's personal onboarding).
  HomeDataState _businessData() {
    final active = businessData.active;
    return HomeDataState(
      card: _card,
      balanceFunded: active,
      hasRecipients: active,
      hasSpending: active,
      hasBills: active,
    );
  }

  /// Transfer's and Upcoming's people: the business's, never personal's.
  List<Favorite> get _favorites => _biz ? businessData.favorites : mockFavorites;
  List<Favorite> get _recent => _biz ? businessData.recent : mockRecent;

  void _initOnboarding() {
    if (widget.onboarding != OnboardingStage.none) _data.setOnboarding(widget.onboarding);
    widget.configure?.call(_data);
  }
  HomeMenuHandle? _menu;
  final _scroll = ScrollController();

  /// 0 = pocket closed (card peeks), 1 = open (whole card + actions).
  late final AnimationController _pocket = AnimationController(vsync: this, duration: CardPocket.duration);

  /// The More menu: 0 closed → 1 open, with a springy settle.
  late final AnimationController _more = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    reverseDuration: const Duration(milliseconds: 300),
  );
  late final Animation<double> _moreCurve = CurvedAnimation(
    parent: _more,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeInQuad,
  );
  bool _moreOpen = false;

  // Figma frame positions (status bar = 60).
  static const _topBarY = 36.0;

  /// The Dock sits low, just over the home indicator.
  static double _dockBottom(EdgeInsets safe) => safe.bottom > 0 ? safe.bottom - 12 : 12;

  /// Before the account is open (stage 0 and 0.x), the onboarding header
  /// takes the card's place. From stage 1 Home starts with the card's spot,
  /// exactly where the returning Home has it; there's no greeting.
  bool get _onboarding => _data.onboarding.locked;

  /// How far the panel moves down for the onboarding header.
  static const _onboardingLead = 110 + onboardingHeaderHeight + 8 - CardPocket.panelTop;

  /// The personal Home redraws when the app comes back from business, so
  /// nothing it drew meanwhile shows business data.
  void _modeChanged() {
    if (!inBusiness && mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    // Latest release: every module reads its own data while this Home shows.
    if (!_biz) setLatestRelease(_latest);
    // A payment there updates Home at once (balance, widgets, totals).
    latestPaid.addListener(_paidChanged);
    // A new photo shows on Home's avatar at once.
    _settings.addListener(_settingsChanged);
    // The Demo sheet's "Examples": the demo switches that used to be in Profile.
    demoExamples = _examples;
    if (!_biz) appMode.addListener(_modeChanged);
    _card.addListener(_syncPocket);
    // A scheduled bill can tick Getting started; a new customer sees only
    // what they schedule.
    _upcoming.addListener(_data.refresh);
    _data.addListener(_syncUpcoming);
    _syncUpcoming();
    _initOnboarding();
    _home.load().then((_) {
      if (mounted) _syncChecklist();
    });
    _syncChecklist();
  }

  late final UpcomingBook _upcoming = upcomingBook;

  void _syncUpcoming() => _upcoming.showSeed = _data.hasBills;

  /// Upcoming Payments; "Schedule" (the empty widget) opens on "What do you
  /// want to schedule?".
  void _openUpcoming(String? action) => openUpcomingPayments(
    context,
    book: _upcoming,
    intent: action == 'Schedule' ? const OpenAdd() : null,
    fromAccount: _account.accountNo,
    onAddMoney: _openAddMoney,
    favorites: _data.hasRecipients == false ? const [] : _favorites,
    recent: _data.hasRecipients == false ? [..._data.paid] : _recent,
  );

  /// Getting started is on Home while the customer is setting up (and hasn't
  /// hidden it); once everything was done and celebrated, it leaves.
  void _syncChecklist() {
    if (_data.wantsChecklist) {
      _home.showChecklist();
    } else {
      _home.hideChecklist();
    }
  }

  /// Dev preview: Day 1, After first Add Money, Returning.
  void _preview(HomeStage s) {
    _data.apply(s);
    _syncChecklist();
  }

  void _syncPocket() {
    if (_card.open) {
      _pocket.forward();
    } else {
      _pocket.reverse();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final a in DashAssets.all) {
      precacheImage(AssetImage(a), context);
    }
  }

  void _paidChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    latestPaid.removeListener(_paidChanged);
    if (demoExamples == _examples) demoExamples = null;
    _settings.removeListener(_settingsChanged);
    appMode.removeListener(_modeChanged);
    PNToast.floor = null;
    if (widget.account == null) _account.dispose();
    _card.removeListener(_syncPocket);
    _upcoming.removeListener(_data.refresh);
    _data.removeListener(_syncUpcoming);
    _data.dispose();
    _buddy.dispose();
    _settings.dispose();
    _family.dispose();
    if (widget.card == null) _card.dispose();
    _pocket.dispose();
    _more.dispose();
    _scroll.dispose();
    _home.dispose();
    super.dispose();
  }

  void _toast(String m) => showPNToast(context, m);

  /// The nav bar's tabs (Figma "Selise Bank"). Home is this screen; the
  /// others open their flows on top of it.
  static const _navItems = [
    PNNavItem(icon: HugeIcons.strokeRoundedHome04, label: 'Home'),
    PNNavItem(icon: HugeIcons.strokeRoundedAnalytics01, label: 'Analytics'),
    PNNavItem(icon: HugeIcons.strokeRoundedUserGroup, label: 'Beneficiary'),
    PNNavItem(icon: HugeIcons.strokeRoundedScan, label: 'QR Code'),
  ];

  /// The More menu's apps (All Apps), top of the wheel first.
  static const _moreApps = [
    (PNApp.transfer, HugeIcons.strokeRoundedArrowDataTransferHorizontal, 'Transfer'),
    (PNApp.pay, HugeIcons.strokeRoundedInvoice03, 'Pay bills'),
    (PNApp.topup, HugeIcons.strokeRoundedSmartPhone01, 'Top Up'),
    (PNApp.addmoney, HugeIcons.strokeRoundedWallet01, 'Add Money'),
    (PNApp.statement, HugeIcons.strokeRoundedFile02, 'Statement'),
    (PNApp.contacts, HugeIcons.strokeRoundedUserMultiple, 'My Bennys'),
    (PNApp.transactions, HugeIcons.strokeRoundedClock01, 'History'),
    (PNApp.upcoming, HugeIcons.strokeRoundedCalendar03, 'Upcoming'),
    (PNApp.savings, HugeIcons.strokeRoundedPiggyBank, 'Savings'),
    (PNApp.expenditure, HugeIcons.strokeRoundedPieChart, 'Wealth'),
    (PNApp.loan, HugeIcons.strokeRoundedBank, 'Loan'),
    (PNApp.nowadvance, HugeIcons.strokeRoundedFlash, 'NOW Advance'),
    (PNApp.circle, HugeIcons.strokeRoundedDivideSign, 'Split NOW'),
    (PNApp.family, HugeIcons.strokeRoundedUserLove01, 'Family'),
    (PNApp.myQr, HugeIcons.strokeRoundedQrCode, 'My QR'),
    (PNApp.support, HugeIcons.strokeRoundedCustomerSupport, 'Support'),
    (PNApp.settings, HugeIcons.strokeRoundedSettings02, 'Settings'),
  ];

  /// Pinned at the bottom of the rail: Analytics and QR.
  static const _railPinned = [
    (PNApp.expenditure, HugeIcons.strokeRoundedAnalytics01, 'Analytics'),
    (PNApp.scan, HugeIcons.strokeRoundedScan, 'QR Code'),
  ];

  /// The rail's apps: the More list without what's pinned.
  static final _railApps = [
    for (final a in _moreApps)
      if (a.$1 != PNApp.expenditure) a,
  ];

  /// The More menu in the style the brand picked ([FeatureFlags.moreMenu]).
  Widget _moreMenu(double width, double height, double dockBottom) {
    final items = [for (final (_, icon, label) in _moreApps) PNArcItem(icon: icon, label: label)];
    void select(int i) {
      _setMore(false);
      _open(_moreApps[i].$1);
    }

    final barTop = height - dockBottom - PNNavBar.height;
    return switch (FeatureFlags.moreMenu) {
      MoreMenuStyle.wheel => PNArcMenu(
        items: items,
        progress: _moreCurve,
        anchor: Offset(width - PNSpace.navBarInset - PNNavBar.height / 2, barTop + PNNavBar.height / 2),
        onSelect: select,
        onDismiss: () => _setMore(false),
      ),
      MoreMenuStyle.grid => PNGridMenu(
        items: items,
        progress: _moreCurve,
        // The tab capsule: from the left inset to just before More.
        from: Rect.fromLTWH(
          PNSpace.navBarInset,
          barTop,
          width - PNSpace.navBarInset * 2 - PNNavBar.height - PNNavBar.gap,
          PNNavBar.height,
        ),
        onSelect: select,
        onDismiss: () => _setMore(false),
      ),
    };
  }

  void _setMore(bool open) {
    if (open == _moreOpen) return;
    HapticFeedback.lightImpact();
    setState(() => _moreOpen = open);
    final run = open ? _more.forward() : _more.reverse();
    // Rebuild once it's shut, so the closed wheel leaves the tree.
    run.whenComplete(() => mounted ? setState(() {}) : null);
  }

  void _onNavTab(int i) => switch (i) {
    1 => _open(PNApp.transactions),
    2 => _open(PNApp.contacts),
    3 => _open(PNApp.scan),
    _ => null,
  };

  void _open(PNApp app, [String? action]) {
    // App NOW is Home's own overlay, whoever handles the apps.
    if (app == PNApp.appnow) {
      showAppNow(
        context,
        controller: _home,
        onOpen: _open,
        onAddWidget: (a) => showWidgetGallery(
          context,
          controller: _home,
          app: a,
          onAdded: () {
            if (_scroll.hasClients) _scroll.animateTo(0, duration: PNMotion.sheetIn, curve: PNMotion.sheet);
          },
        ),
      );
      return;
    }
    if (widget.onOpenApp != null) return widget.onOpenApp!(context, app, action);
    // Not reachable from business at all.
    if (_biz && HomeController.notInBusiness.contains(app)) return;
    if (app == PNApp.transfer && _openTransfer(action)) return;
    // Business's Collections today: the Transactions sheet, today's Merchant
    // QR payments only (the same rows and details), with Show QR.
    if (app == PNApp.collections && action == 'Show QR') return _showMyQr();
    if (app == PNApp.collections) {
      final now = DateTime.now();
      showTransactionsSheet(
        context,
        now: now,
        title: 'Collections today',
        only: (t) =>
            t.channel == 'Collection' && t.at.year == now.year && t.at.month == now.month && t.at.day == now.day,
        onShowQr: _showMyQr,
      );
      return;
    }
    if (app == PNApp.myQr || (app == PNApp.scan && action == 'My QR')) return _showMyQr();
    if (app == PNApp.scan && _openTransfer('Scan QR')) return;
    if (app == PNApp.pay) return _openBillPay(action);
    if (app == PNApp.upcoming) return _openUpcoming(action);
    if (app == PNApp.topup) return _openTopUp(action);
    if (app == PNApp.contacts) return _openContacts(action);
    if (app == PNApp.circle) return _openCircle(action);
    if (app == PNApp.family) return _openFamily();
    if (app == PNApp.business) return _openSme();
    if (app == PNApp.savings) return _openSavings(action);
    if (app == PNApp.support) return _openFeedback(action);
    if (app == PNApp.loan || app == PNApp.wegrow) return _openLoan(action);
    if (app == PNApp.nowadvance && (action == 'See how' || !_data.loanEligible)) return _showLoansExplainer();
    if (app == PNApp.nowadvance) return _openAdvance();
    if (app == PNApp.addmoney) return _openAddMoney();
    if (app == PNApp.settings) return _openSettingsAt(action);
    // Statement: the account's history (the Transactions widget opens it
    // too in Latest release, as released).
    if (app == PNApp.statement || (app == PNApp.transactions && _latest)) {
      showTransactionsSheet(context, title: 'Statement', period: TxnPeriod.month);
      return;
    }
    if (app == PNApp.transactions) {
      showTransactionsSheet(context);
      return;
    }
    // Wealth Management (Business Overview): rises from the bottom; its rows
    // open the apps as Home does.
    // Latest release has Expenditure (the release's), not Wealth.
    if (app == PNApp.expenditure && _latest) {
      showMyExpenditure(context);
      return;
    }
    if (app == PNApp.expenditure) {
      Navigator.of(context).push(
        PageRouteBuilder(
          transitionDuration: PNMotion.sheetIn,
          reverseTransitionDuration: PNMotion.base,
          pageBuilder: (_, a, _) => SlideTransition(
            position: Tween(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
            child: WealthScreen(
              open: _open,
              openUpcoming: (intent) => openUpcomingPayments(
                context,
                book: _upcoming,
                intent: intent,
                fromAccount: _account.accountNo,
                onAddMoney: _openAddMoney,
                favorites: _data.hasRecipients == false ? const [] : _favorites,
                recent: _data.hasRecipients == false ? [..._data.paid] : _recent,
              ),
              openBuddy: _biz ? null : (month) => _openBuddy(topic: BuddyTopic.money(month)),
              balance: _account.balance,
              empty: _data.flow == FlowDataState.empty,
              firstDeposit: _data.flow == FlowDataState.firstDeposit ? _data.firstDeposit : null,
            ),
          ),
        ),
      );
      return;
    }
    _toast(action == null ? 'Opening ${app.content.title}' : '${app.content.title} · $action');
  }

  /// Transfer widget entry points. A tapped person opens at "How much?"; the
  /// scan button opens the scanner; the search bar and every "New" open with
  /// the field focused; Favorites / bKash / Nagad / Bank / Wallet
  /// open "Whom are you sending to?" showing only those saved people; the rest
  /// start at "Whom are you sending to?".
  bool _openTransfer(String? action) {
    final person = action != null && action.startsWith('Send to ') ? action.substring(8) : null;
    final recent = _biz ? null : mockRecentRecipients.where((r) => r.firstName == person).firstOrNull;
    // A new customer's lists: nobody yet, then whoever they've paid.
    final fresh = _data.hasRecipients == false;
    final to = person == null
        ? null
        : (fresh ? _data.paid : [..._favorites, ..._recent]).where((f) => f.firstName == person).firstOrNull ??
              (recent == null
                  ? null
                  : Favorite(
                      name: recent.name,
                      account: digitsOf(recent.account),
                      bank: ownBank,
                      color: recent.color,
                      lastAmount: recent.lastAmount.round(),
                    ));
    if (action == 'Own A/C') return false;
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
          child: TransferScreen(
            fromName: _fromName,
            to: to,
            scanFirst: action == 'Scan QR',
            searchFirst: action == 'Search' || action == 'New transfer',
            filter: ContactFilter.fromAction(action),
            fromAccount: _account.accountNo,
            favorites: fresh ? const [] : _favorites,
            recent: fresh ? [..._data.paid] : _recent,
            onSent: fresh ? _data.addPaid : null,
            onIncreaseLimits: () {
              Navigator.of(context).pop();
              _showAccount();
            },
          ),
        ),
      ),
    );
    return true;
  }

  /// Pay (and the Upcoming widget's Pay / Add bill): "Which bill are you paying?".
  /// From the Pay Bills widget: a saved biller with its answers filled in
  /// ("Saved:{i}"), or All billers on a kind's chip ("Category:{name}").
  void _openBillPay([String? action]) {
    final parts = action?.split(':') ?? const [];
    final saved = parts.length == 2 && parts.first == 'Saved'
        ? payBillsBook.saved.elementAtOrNull(int.tryParse(parts[1]) ?? -1)
        : null;
    final kind = parts.length == 2 && parts.first == 'Category'
        ? BillCategory.values.where((k) => k.label == parts[1]).firstOrNull
        : null;
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
          child: BillPayScreen(
            fromName: _fromName,
            fromAccount: _account.accountNo,
            start: saved,
            kind: kind,
            // Day 1: no favourites or history yet (bills paid this session still show).
            // Business never shows personal billers.
            saved: _data.hasBills && !_biz ? payBillsBook.saved : const [],
            recent: _data.hasBills && !_biz ? null : const [],
            // The widget's month, so the bill matches what it showed.
            directory: saved == null ? const MockBillDirectory() : PayBillsDirectory(payBillsBook),
          ),
        ),
      ),
    );
  }

  /// Top Up (Payments folder and quick action): "Who are you topping up?".
  /// Top Up. From the widget: a person and an amount or pack land on the
  /// review (the PIN still follows); a person alone, their amount or packs
  /// step; "Any number", "Who?" with the field focused.
  void _openTopUp([String? action]) {
    final parts = action?.split(':') ?? const [];
    TopUpPerson? to;
    int? amount;
    Pack? pack;
    var start = TopUpStart.auto;
    switch (parts) {
      case ['Review', final n, final a]:
        to = personFor(n);
        amount = int.tryParse(a);
      case ['Pack', final n, final id]:
        to = personFor(n);
        pack = mockPackById(id);
      case ['Amount', final n]:
        to = personFor(n);
        start = TopUpStart.amount;
      case ['Packs', final n]:
        to = personFor(n);
        start = TopUpStart.packs;
      case ['Search']:
        start = TopUpStart.search;
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
          child: TopUpScreen(
            fromName: _fromName,
            fromAccount: _account.accountNo,
            // Day 1, like Transfer and Pay Bill: nobody topped up yet, so Recent says what will show.
            recent: _data.hasRecipients == false || _biz ? const [] : mockTopUpRecent,
            to: to,
            amount: amount,
            pack: pack,
            startAt: start,
          ),
        ),
      ),
    );
  }

  /// NOW Buddy (the Dock): its chats live as long as Home.
  late final _buddy = BuddyController(firstName: _settings.displayName.trim().split(' ').first);

  void _openBuddy({bool past = false, BuddyTopic? topic}) =>
      openNowBuddy(context, controller: _buddy, openFlow: _buddyFlow, showPast: past, topic: topic);

  /// A NOW Buddy card opens the existing flow, unchanged, and says how it
  /// ended (a ticket, a name, an amount) when the flow tells us. Left
  /// part-way: null, so the chat adds nothing.
  Future<BuddyReturn?> _buddyFlow(BuildContext context, BuddyCard card) async {
    final book = feedbackBook;
    Future<Submission?> submitted(SubmissionKind kind, String category) async {
      final before = {for (final s in book.submissions) s.id};
      await openFeedback(context, book: book, start: kind, category: category);
      return book.submissions.where((s) => !before.contains(s.id)).firstOrNull;
    }

    switch (card) {
      case BuddyCard.complaint:
        final s = await submitted(SubmissionKind.complaint, 'Fund Transfer');
        if (s == null || !context.mounted) return null;
        return BuddyReturn(
          note: 'Complaint ${s.id} submitted',
          link: (label: 'View', onTap: () => openSubmission(context, s)),
          followUp: 'Done. You’ll find it in Feedback & Support.',
        );
      case BuddyCard.problem:
        final s = await submitted(SubmissionKind.feedback, 'Payment or Bill Issues');
        if (s == null) return null;
        return BuddyReturn(note: 'Feedback ${s.id} submitted', followUp: 'Thanks. The team will look into it.');
      case BuddyCard.balance:
        // The balance stays behind the eye, as always; nothing to note.
        await showAccountSheet(context, account: _account, toast: _toast, onAddMoney: _openAddMoney);
        return const BuddyReturn(followUp: 'Anything else I can help with?');
      case BuddyCard.bennys:
        final contacts = mockContacts();
        final before = contacts.length;
        await Navigator.of(context).push(
          PageRouteBuilder<void>(
            transitionDuration: PNMotion.sheetIn,
            reverseTransitionDuration: PNMotion.base,
            pageBuilder: (_, a, _) => SlideTransition(
              position: Tween(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
              child: ContactsScreen(
                contacts: contacts,
                fromAccount: _account.accountNo,
                account: _account,
                onUpgrade: _openUpgrade,
              ),
            ),
          ),
        );
        if (contacts.length <= before) return null;
        final added = contacts.last;
        return BuddyReturn(
          note: '${added.name} added to My Bennys',
          followUp: '${added.firstName} is saved. Pay them from Transfer in a tap.',
        );
      case BuddyCard.bill:
        ({String biller, int total})? paid;
        await Navigator.of(context).push(
          PageRouteBuilder<void>(
            transitionDuration: PNMotion.sheetIn,
            reverseTransitionDuration: PNMotion.base,
            pageBuilder: (_, a, _) => SlideTransition(
              position: Tween(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
              child: BillPayScreen(
            fromName: _fromName,
                fromAccount: _account.accountNo,
                saved: _data.hasBills ? payBillsBook.saved : const [],
                recent: _data.hasBills ? null : const [],
                onPaid: (biller, total) => paid = (biller: biller, total: total),
              ),
            ),
          ),
        );
        final p = paid;
        if (p == null) return null;
        return BuddyReturn(
          note: '${p.biller} bill paid · ${pnTaka(p.total, decimals: false).replaceFirst(' ', '')}',
          followUp: 'All paid. Anything else?',
        );
      case BuddyCard.block:
        if (!_card.canOpen) {
          _toast('You don’t have a card yet');
          return null;
        }
        await openCardFlow(context, _cardHost, CardFlowKind.block);
        if (!_card.stopped) return null;
        return const BuddyReturn(
          note: 'Card blocked · just now',
          followUp: 'Your card is blocked. Unblock it any time from Card.',
        );
    }
  }

  /// My Bennys: people and the accounts saved for them, and your own.
  /// My Bennys, shared with the Home widget: the list, a Benny's page (or
  /// their add step), search, a new Benny; or one of a Benny's accounts,
  /// straight to its flow at the amount step.
  void _openContacts([String? action]) {
    final parts = action?.split(':') ?? const [];
    Contact? who(String id) => bennyBook.contacts.where((c) => '${c.id}' == id).firstOrNull;
    final Widget screen;
    switch (parts) {
      case ['Pay', final id, final i] when who(id) != null:
        final c = who(id)!;
        final a = c.accounts.elementAtOrNull(int.tryParse(i) ?? -1);
        if (a == null) return;
        screen = bennyFlow(c, a, fromAccount: _account.accountNo);
      default:
        screen = ContactsScreen(
          fromAccount: _account.accountNo,
          bennys: bennyBook,
          account: _account,
          onUpgrade: _openUpgrade,
          open: parts.length == 2 && parts.first == 'Page' ? who(parts[1]) : null,
          searchFirst: action == 'Search',
          addNew: action == 'Add',
        );
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
          child: screen,
        ),
      ),
    );
  }

  /// Split NOW: the landing, or on to New Request, Connect or a person's
  /// profile (the Circle widget). It needs an open account.
  /// Family: the parent's side of Prime NOW Kids, kept while Home is up.
  late final _family = FamilyState();

  /// Business (SME): the person's one business. Before its account opens,
  /// its opening; once open, its SME mPIN, then business mode.
  void _openSme() {
    if (!_settings.profile.hasAccount) return _showLocked(AppItem(PNApp.business));
    openSme(context, sme: smeBook, profile: _settings.profile, onEnter: _enterBusiness);
  }

  /// Business mode: the business Home slides in from the right in place of
  /// the SME mPIN screen; "⇄ Personal" slides it back off.
  void _enterBusiness() {
    if (!mounted) return;
    BusinessShell.enter(
      context,
      home: (onPersonal) => DashboardScreen(
        key: ValueKey(('business', businessData.active, smeBook.demo)),
        onPersonal: onPersonal,
        settingsProfile: widget.settingsProfile,
        devPreview: false,
        onBiometric: widget.onBiometric,
        onUsername: widget.onUsername,
        // Logging out leaves business first; the next login is personal.
        onLogout: () {
          Navigator.of(context).popUntil((r) => r.isFirst);
          widget.onLogout != null ? widget.onLogout!() : _toast('Logged out — back to Login');
        },
      ),
    );
  }

  void _openFamily() {
    void locked() => _showLocked(AppItem(PNApp.family));
    if (!_family.accountOpen) return locked();
    openFamily(
      context,
      FamilyHost(
        family: _family,
        account: _account,
        profile: _settings.profile,
        onAddMoney: _openAddMoney,
        onSendMoney: _sendToKid,
        onLocked: locked,
      ),
    );
  }

  /// A child's account sheet → Send money: Transfer, to them.
  void _sendToKid(Kid k) => Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: TransferScreen(
            fromName: _fromName,
          to: Favorite(
            name: '${k.name} (Prime First)',
            account: '29012230${k.account}',
            bank: ownBank,
            color: k.color,
            lastAmount: 0,
          ),
          fromAccount: _account.accountNo,
        ),
      ),
    ),
  );

  void _openCircle(String? action) => openMyCircle(
    context,
    hasAccount: _settings.profile.hasAccount,
    owner: (name: _settings.name, last4: _account.last4),
    action: action,
  );

  SavingsFrom get _savingsFrom =>
      (balance: _account.balance, name: defaultSavingsFrom.name, account: _account.accountNo.replaceAll(' ', ''));

  /// Savings. A named savings ("Savings:id", "Pay now:id") opens
  /// its detail (on the pay step for Pay now); Start a Deposit, and
  /// everything when nothing is running or matured, opens the hub; the rest
  /// (the icon, a widget, See all) opens My Savings.
  void _openSavings([String? action]) {
    final parts = action?.split(':');
    final verb = parts?.first;
    final h = parts != null && parts.length == 2 ? _savings.byId(parts[1]) : null;
    if (h != null) {
      openSavingsDetail(context, h, book: _savings, from: _savingsFrom, pay: verb == 'Pay now');
    } else if (verb == 'Start a Deposit' || verb == 'Start saving' || !_savings.hasActive) {
      openSavingsHub(
        context,
        book: _savings,
        from: _savingsFrom,
        // View deposit: its detail, with My Savings beneath.
        onView: (h) {
          Navigator.of(context).pop();
          _openMySavings();
          openSavingsDetail(context, h, book: _savings, from: _savingsFrom);
        },
      );
    } else {
      _openMySavings();
    }
  }

  void _openMySavings() =>
      Navigator.of(context).push(savingsSheetRoute(MySavingsScreen(book: _savings, from: _savingsFrom)));

  /// The account sheet; its Add money rows open Add Money part-way in. Before
  /// the account is open it only offers to open (or finish opening) one.
  void _showAccount() => showAccountSheet(
    context,
    account: _account,
    toast: _toast,
    onAddMoney: _openAddMoney,
    noAccount: switch (_data.onboarding) {
      OnboardingStage.openAccount => (label: 'Open an account', onTap: _openAccount),
      OnboardingStage.resume => (label: 'Finish opening your account', onTap: _resume),
      _ => null,
    },
    onUpgrade: _openUpgrade,
  );

  /// Settings' switches and choices, kept while Home is up.
  late final _settings = SettingsState(
    widget.settingsProfile,
    onBiometric: widget.onBiometric,
    onUsername: widget.onUsername,
    onProfile: widget.onProfile,
  );

  /// Settings (the Dock): a full page over Home. Account details is the
  /// account sheet; Log out goes back to the login.
  void _openSettings() => openSettings(
    context,
    account: _account,
    settings: _settings,
    onAccountDetails: _showAccount,
    onOpenAccount: _openAccount,
    onResume: _resume,
    onOpenSavings: _openMySavings,
    onLogout: () => widget.onLogout != null ? widget.onLogout!() : _toast('Logged out — back to Login'),
  );

  /// My QR (the Dock, Scan's quick action, the Settings widget): the same
  /// sheet as the Settings page's. There's no QR before the account opens.
  void _showMyQr() => _biz
      ? showMyQr(context, name: businessName, last4: businessLast4, merchant: true)
      : _settings.profile.hasAccount
      ? showMyQr(context, name: _settings.name, last4: _account.last4, data: _account.payLink())
      : _toast('Your QR is ready once your account is open');

  /// The business Home's Demo sheet (hold the seal): where the business is.
  /// Not opened yet or under review leaves business for the personal Home,
  /// where Business opens on that state.
  void _showBusinessDemo() => showGlassSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 4),
          Text('Show the business as', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 12),
          ChoiceList<SmeDemo>(
            items: [
              for (final d in const [SmeDemo.justOpened, SmeDemo.active, SmeDemo.notOpened, SmeDemo.review])
                (value: d, title: d.label, line: d.line, tag: null),
            ],
            current: smeBook.demo,
            onPick: (d) {
              Navigator.of(ctx).pop();
              setBusinessDemo(d);
              if (!d.open) widget.onPersonal!();
            },
          ),
        ],
      );
    },
  );

  /// The Settings widget: the page, or straight into one of its inner pages
  /// (the same pages the page opens; switches stay inside them).
  void _openSettingsAt(String? action) {
    void inner(Widget page) =>
        Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => ObPage(child: page)));
    switch (action) {
      case SettingsAction.accountDetails:
        _showAccount();
      case SettingsAction.nominees:
        openNomineeManagement(context, hasAccount: _settings.profile.hasAccount);
      case SettingsAction.security:
        inner(SecurityPage(settings: _settings));
      case SettingsAction.preferences:
        inner(PreferencesPage(settings: _settings));
      case SettingsAction.help:
        inner(const HelpPage());
      case SettingsAction.profile:
        // Into account opening: My Profile closes first.
        openMyProfile(
          context,
          settings: _settings,
          onOpenAccount: () {
            Navigator.of(context).pop();
            _openAccount();
          },
          onResume: () {
            Navigator.of(context).pop();
            _resume();
          },
        );
      case SettingsAction.qr:
        _showMyQr();
      case SettingsAction.openAccount:
        _openAccount();
      case SettingsAction.resume:
        _resume();
      default:
        _openSettings();
    }
  }

  /// Feedback & Support: the hub; the widget's (+) and the quick actions
  /// start that kind; a submission (the widget) opens its detail.
  void _openFeedback(String? action) {
    final book = widget.feedback ?? feedbackBook;
    final parts = action?.split(':') ?? const [];
    switch (parts) {
      case ['Submission', final id]:
        if (book.byId(id) case final s?) openSubmission(context, s);
      // "Just used Add Money?": that kind with the feature's category set.
      case ['Flow', final kind, final feature]:
        final complaint = kind == SubmissionKind.complaint.name;
        final c = flowCategories[feature];
        openFeedback(
          context,
          book: book,
          start: complaint ? SubmissionKind.complaint : SubmissionKind.feedback,
          category: complaint ? c?.complaint : c?.feedback,
          sub: complaint ? c?.sub : null,
        );
      default:
        final start = SubmissionKind.values.where((k) => k.action == action).firstOrNull;
        openFeedback(context, book: book, start: start);
    }
  }

  /// Loan: the hub; the widget's Get a loan ("Which invoice?"), an invoice
  /// (its review), a loan (its detail) and Add money (the shortfall filled in).
  void _openLoan(String? action) {
    final book = widget.loans ?? loanBook;
    void addMoney(int amount) => _addMoney(amount: amount);
    switch (action?.split(':') ?? const []) {
      case ['Loan', final id]:
        if (book.byId(id) case final l?) openLoanDetail(context, book: book, loan: l, addMoney: addMoney);
      case ['Invoice', final no]:
        openLoan(context, book: book, addMoney: addMoney, invoice: no);
      case ['AddMoney', final amount]:
        addMoney(int.parse(amount));
      case [LoanAction.getLoan]:
        openLoan(context, book: book, addMoney: addMoney, start: LoanStart.invoice);
      default:
        openLoan(context, book: book, addMoney: addMoney);
    }
  }

  /// Edit mode's Reset: widgets and icons back to the default layout (the
  /// Dock and hidden apps stay).
  Future<void> _resetHome() async {
    final ok = await showPNAlert(
      context,
      title: 'Reset Home?',
      message: 'Your widgets and icons go back to the default layout.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    _home.resetLayout();
    _toast('Home reset');
  }

  /// Simplified → Regular (Full KYC), from the account sheet.
  void _openUpgrade() => openUpgrade(context, account: _account, profile: widget.upgradeProfile);

  /// Add Money: into this account, from a Prime Bank account or card or
  /// through the payment partner's page.
  void _openAddMoney([AddMoneyStart start = AddMoneyStart.sources]) => _addMoney(start: start);

  /// Add Money with a source (and amount) filled in: the Add Money widget.
  void _addMoney({AddMoneyStart start = AddMoneyStart.sources, MoneySource? from, int? amount}) =>
      Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: AddMoneyScreen(
          start: start,
          from: from,
          amount: amount,
          toAccount: _account.accountNo,
          toName: _fromName,
        ),
      ),
    ),
  );

  /// NOW Advance: borrowing against a fixed deposit.
  void _openAdvance() => Navigator.of(context).push(
    PageRouteBuilder(
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: AdvanceScreen(fromAccount: _account.accountNo, fromName: _fromName),
      ),
    ),
  );

  void _openFolder(String id) => showFolder(context, controller: _home, folderId: id, onOpen: _open);

  void _showMenu(String id, Rect Function() anchor) {
    _menu?.close();
    _menu = showHomeMenu(
      context,
      controller: _home,
      id: id,
      anchor: anchor,
      onEdit: _startEdit,
      onEditWidget: _editWidget,
      onOpenFolder: _openFolder,
      onRemove: _confirmRemove,
      toast: _toast,
      onClosed: () => setState(() => _menu = null),
    );
    setState(() {});
  }

  void _startEdit() {
    _home.setEditing(true);
    _toast('Editing Home Screen — drag widgets and apps, tap ✓');
  }

  void _editWidget(String id) => showEditWidget(context, controller: _home, id: id, data: _data);

  /// New widgets go to the top of Home (like iOS), so scroll there to show it.
  void _openGallery() => showWidgetGallery(
    context,
    controller: _home,
    onAdded: () {
      _home.setEditing(true);
      if (_scroll.hasClients) _scroll.animateTo(0, duration: PNMotion.sheetIn, curve: PNMotion.sheet);
    },
  );

  /// Minus badge / menu Remove: confirm like iOS, then remove.
  Future<void> _confirmRemove(String id) async {
    final item = _home.find(id);
    if (item == null) return;
    final widget = item is! FolderItem && item.size.isWidget;
    final ok = await showPNAlert(
      context,
      title: widget ? 'Remove “${item.widgetName}” Widget?' : 'Remove “${item.title}”?',
      message: widget
          ? 'Removing this widget won’t delete any of your data.'
          : item is FolderItem
          ? 'Its apps go back on Home.'
          : 'It stays in All Apps, so you can add it back any time.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    final m = _home.remove(id);
    if (m.isNotEmpty) _toast(m);
  }

  WidgetHooks _hooksFor(String id) => WidgetHooks(
    open: _open,
    savings: _savings,
    appSettings: _settings,
    account: _account,
    feedback: widget.feedback ?? feedbackBook,
    bennys: bennyBook,
    loans: widget.loans ?? loanBook,
    topUps: topUpHistory,
    payBills: payBillsBook,
    editSettings: () => _editWidget(id),
    personMenu: (r) => showPersonMenu(context, person: r, open: _open),
    addMoney: ({from, amount, newSource = false}) =>
        _addMoney(start: newSource ? AddMoneyStart.primeNumber : AddMoneyStart.sources, from: from, amount: amount),
    checklistTask: _runTask,
    hideChecklist: _hideChecklist,
    locked: _showLocked,
  );

  // ── Onboarding (before the account is open) ──

  /// Placeholder until onboarding lands.
  void _openAccount() => widget.onOpenAccount != null ? widget.onOpenAccount!() : _toast('Opening an account…');

  /// Placeholder: account opening at the saved step.
  void _resume() => widget.onResume != null ? widget.onResume!() : _toast('Resuming at ${_data.resumeNext}…');

  /// The header's action for the stage.
  void _onboardingPrimary() => switch (_data.onboarding) {
    OnboardingStage.resume => _resume(),
    OnboardingStage.orderCard => _orderCard(),
    _ => _openAccount(),
  };

  Future<void> _startOver() async {
    if (widget.onStartOver case final f?) return f();
    final ok = await showPNAlert(
      context,
      title: 'Start over?',
      message: 'Your progress so far will be cleared.',
      confirmLabel: 'Start over',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    _previewOnboarding(OnboardingStage.openAccount);
    _toast('Progress cleared');
  }

  /// A locked widget: what it is, and the way to unlock it.
  void _showLocked(HomeItem item) => showGlassSheet<void>(
    context,
    builder: (ctx) => LockedSheet(
      item: item,
      stage: _data.onboarding,
      onPrimary: () {
        Navigator.of(ctx).pop();
        _onboardingPrimary();
      },
    ),
  );

  /// Dev preview of an onboarding stage.
  void _previewOnboarding(OnboardingStage s) {
    _data.setOnboarding(s);
    _syncChecklist();
  }

  // ── Getting started ──

  void _runTask(ChecklistTask t) => switch (t.action) {
    ChecklistAction.addMoney => _openAddMoney(),
    ChecklistAction.orderCard => _orderCard(),
    ChecklistAction.faceId => _turnOnFaceId(),
    ChecklistAction.scheduleBill => _open(PNApp.upcoming, 'Schedule'),
    ChecklistAction.none => null,
  };

  void _hideChecklist() {
    _data.setChecklistHidden(true);
    _toast(_home.hideChecklist());
  }

  void _showChecklistAgain() {
    _data.setChecklistHidden(false);
    _home.showChecklist();
    if (_scroll.hasClients) _scroll.animateTo(0, duration: PNMotion.sheetIn, curve: PNMotion.sheet);
  }

  /// What's under the open card, measured (its margins included).
  double _actionsHeight = CardPocket.actionsHeight;

  late final _cardHost = CardHost(
    card: _card,
    account: _account,
    profile: _settings.profile,
    onAddMoney: _openAddMoney,
    clock: homeNow,
  );

  /// The buttons and rows under the open card.
  void _cardAction(CardAction a) => switch (a) {
    CardAction.block => openCardFlow(context, _cardHost, CardFlowKind.block),
    CardAction.unblock => openCardFlow(context, _cardHost, CardFlowKind.unblock),
    CardAction.activate => openCardFlow(context, _cardHost, CardFlowKind.activate),
    CardAction.changePin => openCardFlow(context, _cardHost, CardFlowKind.changePin),
    CardAction.newCard => openCardFlow(context, _cardHost, CardFlowKind.newCard),
    CardAction.support => _open(PNApp.support),
  };

  /// Placeholder for the card-order flow.
  Future<void> _orderCard() async {
    if (_data.hasCard) return;
    if (widget.onOrderCard case final f?) return f();
    final ok = await showPNAlert(
      context,
      title: 'Get your free debit card?',
      message: 'Your virtual card is ready now; the physical card arrives in 5–7 days.',
      confirmLabel: 'Order card',
    );
    if (ok != true || !mounted) return;
    _data.orderCard(homeNow());
    _toast('Card on the way · arrives ${_card.arrives}');
  }

  /// Placeholder for Face ID in Settings.
  Future<void> _turnOnFaceId() async {
    final ok = await showPNAlert(
      context,
      title: 'Turn on Face ID?',
      message: 'Sign in and approve payments with a glance.',
      confirmLabel: 'Turn on',
    );
    if (ok != true || !mounted) return;
    _data.turnOnFaceId();
    _toast('Face ID is on');
  }

  /// Loans before they unlock (placeholder explainer).
  void _showLoansExplainer() => showPNSheet(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      Widget line(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: PNIcon(PNGlyph.check, size: 14, color: c.accentWord),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(t, style: PNTypography.body.copyWith(color: c.textPrimary)),
            ),
          ],
        ),
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PNSheetHeader(title: 'Instant loans'),
          line('Use ${Brand.app} for $loanUnlockMonths months: add money, pay and send.'),
          line('NOW Advance and WeGrow unlock on Home, with your limit.'),
          line('Borrow in minutes; repay from your account.'),
          const SizedBox(height: PNSpace.x3),
        ],
      );
    },
  );

  void _showSpaceMenu(Offset at) {
    _menu?.close();
    _menu = showHomeSpaceMenu(
      context,
      at: at,
      onAddWidget: _openGallery,
      onCustomize: () => showCustomizeSheet(
        context,
        onShowChecklist: !_home.hasChecklist && _data.stage != HomeStage.returning && !_data.checklistComplete
            ? _showChecklistAgain
            : null,
      ),
      onEdit: _startEdit,
    );
  }

  void _holdToEdit() {
    _menu?.close();
    _startEdit();
  }

  @override
  Widget build(BuildContext context) => HomeBackdrop.theme(builder: _page);

  Widget _page(BuildContext context) {
    final c = context.pn.colors;
    final mq = MediaQuery.of(context);
    final palette = HomeBackdrop.palette;
    // Shift every Figma y by the difference between this device's inset and 60.
    final dy = (mq.padding.top < 20 ? 20.0 : mq.padding.top) - 60;
    final top = dy;
    // Toasts float 12pt above the Dock, clear of the header controls.
    final dockBottom = _dockBottom(mq.padding);
    final rail = FeatureFlags.homeNav == HomeNavStyle.rail;
    PNToast.floor = dockBottom + (rail ? 0 : PNNavBar.height) + 12;
    final width = mq.size.width;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette == null ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: PopScope(
        canPop: !_home.editing && _menu == null && !_moreOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          if (_moreOpen) return _setMore(false);
          if (_menu != null) return _menu!.close();
          _home.setEditing(false);
        },
        child: Scaffold(
          backgroundColor: palette?.base ?? c.canvas,
          // One drift clock for the Colorful liquid icon tiles.
          body: PNLiquidClock(
            child: HomeDataScope(
              data: _data,
              child: ListenableBuilder(
                listenable: Listenable.merge([_account, _home, _card, _data]),
              builder: (context, _) => Stack(
                children: [
                  // Fixed background: the light, moving one when it is on,
                  // else Figma "Home/Dashboard" + N glows.
                  if (palette != null)
                    const Positioned.fill(child: HomeBackdropLayer())
                  else
                    Positioned(left: 0, right: 0, top: dy, child: const PNHeroBackground()),
                  NotificationListener<ScrollUpdateNotification>(
                    // Pull down at the top opens the card pocket.
                    onNotification: (n) {
                      if (n.dragDetails != null && n.metrics.pixels < -70 && !_card.open) _card.setOpen(true);
                      return false;
                    },
                    child: SingleChildScrollView(
                      controller: _scroll,
                      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                      // Before the account, the onboarding header sits above the
                      // panel, which eases down to make room and back up after.
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: _onboarding ? _onboardingLead : 0),
                        duration: PNMotion.base,
                        curve: PNMotion.press,
                        builder: (context, lead, _) => AnimatedBuilder(
                          animation: _pocket,
                          builder: (context, _) {
                            final t = CardPocket.curve.transform(_pocket.value);
                            final actions = Curves.easeOut.transform(((_pocket.value - .45) / .55).clamp(0.0, 1.0));
                            final dy = top + lead;
                            // Business: its top area above, the card peeking 42pt.
                            final cardTop = _biz ? BusinessHomeTop.cardTop : CardPocket.cardTop;
                            final panelTop = _biz ? BusinessHomeTop.panelTop : CardPocket.panelTop;
                            // Open: the panel sits under the whole card and what's under
                            // it. Business peeks less (42pt), so it drops further.
                            final drop =
                                CardPocket.openDrop(width, _actionsHeight) +
                                (_biz ? CardPocket.peek - (panelTop - cardTop) : 0);
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                if (_biz)
                                  Positioned(
                                    top: 0,
                                    left: 0,
                                    right: 0,
                                    child: BusinessHomeTop(
                                      onPersonal: widget.onPersonal!,
                                      onAccount: _showAccount,
                                      onAvatar: () => _showProfile(context),
                                      onSealHold: _showBusinessDemo,
                                      editing: _home.editing,
                                    ),
                                  ),
                                if (_onboarding)
                                  Positioned(
                                    top: 110 + top,
                                    left: CardPocket.inset,
                                    right: CardPocket.inset,
                                    child: OnboardingHeader(
                                      stage: _data.onboarding,
                                      onPrimary: _onboardingPrimary,
                                      onStartOver: _startOver,
                                      resumeDone: _data.resumeDone,
                                      resumeNext: _data.resumeNext,
                                    ),
                                  ),
                                if (!_onboarding)
                                  Positioned(
                                    top: cardTop + dy,
                                    left: CardPocket.inset,
                                    right: CardPocket.inset,
                                    child: PocketCard(
                                      card: _card,
                                      onTap: () => _card.canOpen ? _card.toggleOpen() : _orderCard(),
                                    ),
                                  ),
                                Positioned(
                                  top: cardTop + CardPocket.cardHeight(width) + 14 + dy,
                                  left: CardPocket.inset,
                                  right: CardPocket.inset,
                                  child: IgnorePointer(
                                    ignoring: actions < .9,
                                    child: Opacity(
                                      opacity: actions,
                                      child: Transform.translate(
                                        offset: Offset(0, 12 * (1 - actions)),
                                        child: MeasureSize(
                                          onChange: (size) {
                                            if (!mounted || size.height + 32 == _actionsHeight) return;
                                            setState(() => _actionsHeight = size.height + 32);
                                          },
                                          child: CardActions(card: _card, onAction: _cardAction),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Column(
                                  children: [
                                    SizedBox(height: panelTop + dy + drop * t),
                                    _PocketPanel(
                                      minHeight: mq.size.height - (panelTop + dy),
                                      child: Padding(
                                        padding: EdgeInsets.only(bottom: (rail ? 24 : PNNavBar.height + 48) + mq.padding.bottom),
                                        // The rail takes its width off Home's right side.
                                        child: rail
                                            ? Padding(
                                                padding: const EdgeInsets.only(right: PNRailNav.width + 8),
                                                child: _body(width - PNRailNav.width - 8),
                                              )
                                            : _body(width),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  // Over the light, moving background the panel's text passes
                  // under the top bar as Home scrolls: a frosted strip fades in
                  // behind the status bar and the top bar so neither clashes.
                  if (palette != null)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      // Down to just under the top bar (70pt tall).
                      height: top + _topBarY + 78,
                      child: IgnorePointer(
                        child: AnimatedBuilder(
                          animation: _scroll,
                          builder: (context, _) {
                            final offset = _scroll.hasClients ? _scroll.offset : 0.0;
                            final k = ((offset - 40) / 60).clamp(0.0, 1.0);
                            if (k == 0) return const SizedBox.shrink();
                            return Opacity(
                              opacity: k,
                              child: ClipRect(
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                                  child: ColoredBox(color: palette.base.withValues(alpha: .78)),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  // Business: its top area scrolls with Home; only Edit Home's
                  // Add widget and Done stay up here.
                  if (!_biz || _home.editing)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: _topBarY + dy,
                      child: DashboardTopBar(
                        onAccount: () => _showAccount(),
                        onAvatar: () => _showProfile(context),
                        me: (photo: _settings.photo, initials: _settings.initials),
                        editing: _home.editing,
                        onAddWidget: _openGallery,
                        onDone: () => _home.setEditing(false),
                        onReset: _resetHome,
                        // While the card is out, the hold is the card's demo.
                        onLogoHold: _card.open ? () => showCardDemo(context, _card) : widget.onLogoHold,
                      ),
                    ),
                  if (rail && !_onboarding && !_card.open && !_home.editing)
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: _scroll,
                        builder: (context, _) {
                          final offset = _scroll.hasClients ? math.max(0.0, _scroll.offset) : 0.0;
                          final panelTop = _biz ? BusinessHomeTop.panelTop : CardPocket.panelTop;
                          // 13pt under the panel's top edge, which rises as Home scrolls
                          // until it meets the top bar; the rail follows and grows.
                          final minTop = top + _topBarY + 56 + 13;
                          final railTop = math.max(minTop, top + panelTop - offset + 13);
                          return PNRailNav(
                            items: [for (final (_, icon, label) in _railApps) PNArcItem(icon: icon, label: label)],
                            pinned: [for (final (_, icon, label) in _railPinned) PNArcItem(icon: icon, label: label)],
                            top: railTop,
                            // Folded: the panel has reached the top bar and the rail is as long as it gets.
                            showUp: offset > 0 && railTop <= minTop,
                            onSelect: (i) => _open(_railApps[i].$1),
                            onPinned: (i) => _open(_railPinned[i].$1),
                            onEdit: _startEdit,
                            onUp: () => _scroll.animateTo(0, duration: PNMotion.sheetIn, curve: PNMotion.sheet),
                          );
                        },
                      ),
                    ),
                  if (!rail) ...[
                      const Positioned(left: 0, right: 0, bottom: 0, child: _DockFade()),
                      // The More menu sits under the nav bar, so More stays the close button.
                      if (_moreOpen || _more.isAnimating) Positioned.fill(child: _moreMenu(width, mq.size.height, dockBottom)),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: dockBottom,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: PNSpace.navBarInset),
                          child: PNNavBar(
                            items: _navItems,
                            selected: 0,
                            onSelect: _onNavTab,
                            onMore: () => _setMore(!_moreOpen),
                            moreOpen: _moreOpen,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _body(double width) {
    // Long-press on empty Home space: Add Widget · Customize · Edit Home Screen.
    // Widgets and icons win the gesture over it (their detectors sit deeper).
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: _home.editing ? null : (d) => _showSpaceMenu(d.globalPosition),
      child: Column(
        children: [
          const SizedBox(height: 18),
          // Fixed, not a widget: outside the Home layout (stage 1 onward).
          // Business has a limit but no KYC levels: never in business.
          if (!_biz)
            UpgradeCapsule(account: _account, onTap: _openUpgrade, enabled: !_onboarding, editing: _home.editing),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: PNSpace.gutter),
            child: HomeGridView(
              controller: _home,
              actions: HomeGridActions(
                openApp: _open,
                openFolder: _openFolder,
                showMenu: _showMenu,
                holdToEdit: _holdToEdit,
                toast: _toast,
                remove: _confirmRemove,
                hooksFor: _hooksFor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _settingsChanged() {
    if (mounted) setState(() {});
  }

  /// The Demo sheet's Examples (personal only): one topic per demo switch,
  /// each with plain-language choices.
  List<DemoTopic> _examples() {
    if (_biz) return const [];
    final feedback = widget.feedback ?? feedbackBook;
    final loans = widget.loans ?? loanBook;
    const loanLines = {
      LoanDemo.normal: ('Normal', 'A loan running, nothing due soon'),
      LoanDemo.dueSoonShort: ('Due soon', 'Due in a few days, balance too low'),
      LoanDemo.overdue: ('Overdue', 'A repayment is late'),
      LoanDemo.nothingOwed: ('Nothing owed', 'All repaid'),
      LoanDemo.notSetUp: ('Not set up', 'Never borrowed'),
    };
    return [
      (
        title: 'Pay Bills widget',
        line: 'How the widget looks with different bills',
        options: const [
          ('Normal', 'Some bills due this month'),
          ('All paid', 'Every saved bill paid for this month'),
          ('No billers', 'Nothing saved yet: the empty widget'),
        ],
        picked: () => PayBillsDemo.values.indexOf(payBillsBook.demo),
        pick: (i) => payBillsBook.setDemo(PayBillsDemo.values[i]),
      ),
      (
        title: 'Top Up widget',
        line: 'The suggestion the widget leads with',
        options: const [
          ('Auto', 'The app decides from the top-up history'),
          ('Pack ending', 'A data or minutes pack is about to run out'),
          ('Usual top-up', 'A number that usually tops up around now'),
          ('Plain', 'Just your numbers, no suggestion'),
        ],
        picked: () => switch (topUpHistory.forced) {
          null => 0,
          TopUpCard.packEnding => 1,
          TopUpCard.rhythm => 2,
          TopUpCard.plain => 3,
        },
        pick: (i) => topUpHistory.force(const [null, TopUpCard.packEnding, TopUpCard.rhythm, TopUpCard.plain][i]),
      ),
      (
        title: 'My Bennys widget',
        line: 'Your people on Home',
        options: const [
          ('Normal', 'Your Bennys as usual'),
          ('No Bennys', 'Nobody saved yet: the empty widget'),
          ('Pinned', 'The top Benny shown first'),
        ],
        picked: () => BennysDemo.values.indexOf(bennyBook.demo),
        pick: (i) => bennyBook.setDemo(BennysDemo.values[i]),
      ),
      (
        title: 'Feedback widget',
        line: 'What the Feedback card shows',
        options: const [
          ('Auto', 'The app decides'),
          ('Empty', 'Nothing sent yet'),
          ('Latest', 'Your latest feedback and its status'),
          ('After a payment', 'Asks how a payment just went'),
        ],
        picked: () => switch (feedback.forced) {
          null => 0,
          FeedbackCard.empty => 1,
          FeedbackCard.latest => 2,
          FeedbackCard.afterFlow => 3,
        },
        pick: (i) => feedback.force(const [null, FeedbackCard.empty, FeedbackCard.latest, FeedbackCard.afterFlow][i]),
      ),
      (
        title: 'Savings',
        line: 'With or without savings',
        options: const [('Has savings', 'Running DPS and FDs'), ('No savings', 'Nothing opened yet')],
        picked: () => _savings.hasDemo ? 0 : 1,
        pick: (i) => _savings.hasDemo = i == 0,
      ),
      (
        title: 'Loan',
        line: 'Where the loan stands',
        options: [for (final d in LoanDemo.values) loanLines[d]!],
        picked: () => LoanDemo.values.indexOf(loans.demo),
        pick: (i) => loans.load(LoanDemo.values[i]),
      ),
      (
        title: 'Test build',
        line: 'Alpha puts the Feedback widget on Home for testers',
        options: const [
          ('Alpha', 'For testers: the Feedback widget on Home'),
          ('Released', 'What customers get: no Feedback widget by default'),
        ],
        picked: () => AppRelease.isAlpha ? 0 : 1,
        pick: (i) {
          AppRelease.override = i == 0;
          _home.applyRelease();
          if (mounted) setState(() {});
        },
      ),
    ];
  }

  /// When Home opened: the login this sheet reports.
  final _signedIn = DateTime.now();

  /// "10:31 AM today", or "3 Nov" on an earlier day.
  String _since(DateTime t) {
    final now = DateTime.now();
    if (t.year == now.year && t.month == now.month && t.day == now.day) {
      final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
      return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'} today';
    }
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${t.day} ${months[t.month - 1]}';
  }

  /// Profile (tap the photo on Home): only the photo, and a way to log out.
  /// Appearance and Skin live in Settings → Preferences; the demo switches
  /// in the Demo sheet's Examples.
  void _showProfile(BuildContext context) {
    if (_biz) return _showBusinessProfile(context);
    showPNSheet(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        Future<void> photo() => changeProfilePhoto(ctx, _settings);
        return ListenableBuilder(
          listenable: _settings,
          builder: (ctx, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const PNSheetHeader(title: 'Profile'),
              PNPressable(
                onTap: photo,
                scale: .96,
                semanticLabel: _settings.photo == null ? 'Add a profile photo' : 'Change your profile photo',
                child: SizedBox.square(
                  dimension: 124,
                  child: Stack(
                    children: [
                      Positioned(
                        left: 2,
                        top: 2,
                        child: Container(
                          width: 120,
                          height: 120,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: .85), width: 2),
                          ),
                          child: ProfilePhoto(
                            size: 112,
                            photo: _settings.photo,
                            initials: _settings.initials,
                            initialsSize: 38,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFF241A3A), width: 3),
                          ),
                          child: const PNIcon(PNGlyph.camera, size: 15, color: Color(0xFF241A3A)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: PNSpace.x3),
              Text(_account.name, style: PNTypography.title.copyWith(color: c.textPrimary)),
              Text('A/C . . . ${_account.last4}', style: PNTypography.label.copyWith(color: c.textSecondary)),
              const SizedBox(height: 14),
              PNButton.secondary(label: 'Edit photo', size: PNButtonSize.sm, onPressed: photo),
              const SizedBox(height: 26),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white.withValues(alpha: .06),
                  border: Border.all(color: Colors.white.withValues(alpha: .1)),
                ),
                child: Row(
                  children: [
                    PNIcon(PNGlyph.device, size: 22, color: c.textSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Signed in on this iPhone',
                            style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                          ),
                          Text(
                            'Since ${_since(_signedIn)}',
                            style: PNTypography.caption1.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    PNPressable(
                      onTap: () => _confirmLogout(ctx),
                      semanticLabel: 'Log out',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text('Log out', style: PNTypography.bodySemi.copyWith(color: c.danger)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: PNSpace.x3),
            ],
          ),
        );
      },
    );
  }

  /// "Log out of Prime NOW?" as an iOS action sheet, then the same logout
  /// as Settings.
  Future<void> _confirmLogout(BuildContext sheet) async {
    final ok = await showCupertinoModalPopup<bool>(
      context: sheet,
      builder: (ctx) => CupertinoTheme(
        data: const CupertinoThemeData(primaryColor: CupertinoColors.systemBlue),
        child: CupertinoActionSheet(
          message: const Text('Log out of $kBrandApp? You’ll need your mPIN or Face ID to come back.'),
          actions: [
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Log out'),
            ),
          ],
          cancelButton: CupertinoActionSheetAction(
            isDefaultAction: true,
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (sheet.mounted) Navigator.of(sheet).pop();
    if (widget.onLogout case final out?) return out();
    _toast('Logged out — back to Login');
  }

  /// Business: the business's seal and name, its account, Notifications,
  /// Appearance and Log out (unchanged).
  void _showBusinessProfile(BuildContext context) {
    final settings = AppScope.maybeOf(context);
    showPNSheet(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        // Scrolls once the dev switches make it taller than the screen.
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PNSheetHeader(title: 'Profile'),
                const BusinessSeal(size: 72),
                const SizedBox(height: PNSpace.x3),
                Text(_account.name, style: PNTypography.title.copyWith(color: c.textPrimary)),
                Text('A/C . . . ${_account.last4}', style: PNTypography.label.copyWith(color: c.textSecondary)),
                const SizedBox(height: PNSpace.x5),
                // Notifications live here since the header capsule took the bell's place.
                PNListGroup(
                  children: [
                    PNListRow(
                      leading: PNIcon(PNGlyph.bell, size: 20, color: c.textPrimary),
                      title: 'Notifications',
                      subtitle: 'No new notifications',
                      trailing: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: PNIcon(PNGlyph.chevronRight, size: 18, color: c.textSecondary),
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _toast('No new notifications');
                      },
                    ),
                  ],
                ),
                const SizedBox(height: PNSpace.x5),
                if (settings != null) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x2),
                      child: Text('Appearance', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: settings,
                    builder: (_, _) => PNSegmented<AppTheme>(
                      value: settings.appTheme,
                      onChanged: (t) => settings.appTheme = t,
                      items: [for (final t in AppTheme.values) (value: t, label: t.label, icon: null)],
                    ),
                  ),
                  const SizedBox(height: PNSpace.x4),
                  const SizedBox(height: PNSpace.x5),
                ],
                if (kDebugMode && widget.devPreview) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x2),
                      child: Text(
                        'Preview Home (dev)',
                        style: PNTypography.caption1Semi.copyWith(color: c.textSecondary),
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: _data,
                    builder: (_, _) => PNSegmented<OnboardingStage>(
                      value: _data.onboarding,
                      onChanged: _previewOnboarding,
                      items: [for (final s in OnboardingStage.values) (value: s, label: s.label, icon: null)],
                    ),
                  ),
                  const SizedBox(height: PNSpace.x3),
                  ListenableBuilder(
                    listenable: _data,
                    builder: (_, _) => PNSegmented<HomeStage>(
                      value: _data.stage,
                      onChanged: _preview,
                      items: [
                        for (final s in HomeStage.values)
                          (value: s, label: s == HomeStage.funded ? 'First Add Money' : s.label, icon: null),
                      ],
                    ),
                  ),
                  const SizedBox(height: PNSpace.x5),
                ],
                const SizedBox(height: PNSpace.x5),
                PNButton.danger(
                  label: 'Log out',
                  expand: true,
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final ok = await showPNAlert(
                      context,
                      title: 'Log out of ${Brand.app}?',
                      message: 'You’ll need your mPIN to log back in.',
                      confirmLabel: 'Log out',
                      destructive: true,
                    );
                    if (ok != true || !mounted) return;
                    if (widget.onLogout case final out?) return out();
                    _toast('Logged out — back to Login');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Frosted body sheet: background blur 50, white 7% (Figma 1324742851).
/// The content "pocket": rounded top (r34) with a 1px highlight, a soft upward
/// shadow and a light translucent frost, so its lip reads as a physical edge
/// over the card.
class _PocketPanel extends StatelessWidget {
  const _PocketPanel({required this.child, required this.minHeight});

  final Widget child;
  final double minHeight;

  static const _r = BorderRadius.vertical(top: Radius.circular(34));

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return CustomPaint(
      painter: PNOuterShadowPainter(
        radius: _r,
        // A light shadow over the light, moving background: the dark one
        // greys the colours above the panel.
        shadows: [
          BoxShadow(
            color: dark ? const Color(0x730F0528) : const Color(0x1F2A1460),
            offset: const Offset(0, -12),
            blurRadius: 26,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: _r,
        child: BackdropFilter(
          // Heavier, smoother frost (Apple widget surfaces); the cards on it
          // don't blur again (PNFrostedSurface).
          filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            decoration: BoxDecoration(
              color: dark ? Colors.white.withValues(alpha: .07) : Colors.white.withValues(alpha: .72),
              borderRadius: _r,
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: dark ? .28 : .9)),
              ),
            ),
            child: PNFrostedSurface(child: child),
          ),
        ),
      ),
    );
  }
}

/// Bottom fade behind the dock (Figma 3555:53429/53431).
class _DockFade extends StatelessWidget {
  const _DockFade();

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return IgnorePointer(
      child: Container(
        height: 91 + MediaQuery.paddingOf(context).bottom,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0x00000000), Color(0x8C040404)]
                : [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: .55)],
          ),
        ),
      ),
    );
  }
}
