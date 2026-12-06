import '../savings/frost/savings_home.dart';
import '../savings/frost/savings_open.dart';
import '../savings/frost/savings_widgets.dart';
import '../savings/savings_products.dart' show SavingsProduct;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../brand/brand_config.dart';
import '../../design_system/design_system.dart';
import '../account/frost/frost_account_data.dart' as ad;
import '../buddy/buddy_data.dart';
import '../buddy/nova/nova_sheet.dart';
import '../account/frost/frost_account_details_page.dart';
import '../addmoney/frost/frost_add_data.dart';
import '../addmoney/frost/frost_add_page.dart';
import '../beneficiary/frost_bene_add_page.dart';
import '../beneficiary/frost_bene_data.dart';
import '../beneficiary/frost_bene_page.dart';
import '../bills/frost/frost_bill_page.dart';
import '../card/frost/frost_card_details_page.dart';
import '../card/frost/frost_card_insights_sheet.dart';
import '../history/frost_history_data.dart';
import '../history/frost_history_page.dart';
import '../history/frost_ledger.dart';
import '../notifications/frost/frost_notice_data.dart';
import '../notifications/frost/frost_notifications_page.dart';
import '../profile/frost/frost_profile_page.dart';
import '../profile/frost/frost_profile_widgets.dart';
import '../scan/frost/frost_scan_page.dart';
import '../topup/frost/frost_recharge_page.dart';
import '../transfer/frost/frost_transfer_page.dart';
import 'frost_cards_tilted.dart';
import 'frost_nav.dart';
import '../onboarding/opening_pending.dart';
import 'frost_sections.dart';

/// The dark Home (Figma "Selise Banking App" › Homepage, 270:28718).
///
/// The layers, bottom to top (see [PNFrost] for the values):
///
/// - L0 hero: moving beams of blue light on navy ([PNAmbientStyle.hero]). In
///   Figma it is a video; the shader draws it already soft, so it needs no
///   blur pass.
/// - L1: a 50% grey plate frosting the hero.
/// - L2: the hero fades to [PNFrost.canvas] by y = 545.
/// - Header, the balance pager and its dots.
/// - L4: the sheet (48pt top radius, white rim) holding the sections, which
///   scrolls up over the hero. The background stays put.
///
/// The sections on the sheet are in [FrostSections].
/// The live hero + quick-action design. To go back to the original (account
/// chip and glass grid), set this to [FrostHomeVersion.v1].
const frostHomeVersion = FrostHomeVersion.v1;

class HomeFrost extends StatefulWidget {
  const HomeFrost({
    super.key,
    this.version = frostHomeVersion,
    this.intro = false,
    this.pending = const {},
    this.resume,
  });

  /// Account steps skipped in the journey: while any is left, the account isn't open, so the
  /// balance gives way to the steps to finish and every feature is faded and locked.
  final Set<String> pending;

  /// Opens the journey at a step (null: start over). Needed when [pending] isn't empty.
  final void Function(String? step)? resume;

  final FrostHomeVersion version;

  /// Reveal the header, balance, sheet and nav one by one (arriving from the new-account journey).
  final bool intro;

  @override
  State<HomeFrost> createState() => _HomeFrostState();
}

/// Demo accounts until Home reads the real ones.
List<({String mask, String name, double balance})> get _accounts => [
  for (final a in ad.frostAccounts) (mask: '••••••• ${a.last4}', name: a.name, balance: a.balance),
];

class _HomeFrostState extends State<HomeFrost> with SingleTickerProviderStateMixin {
  final _pages = PageController();
  final _scroll = ScrollController();

  /// How far the sheet's frame has been held down to stay pinned (0 until it
  /// reaches its pin, then it grows with the scroll).
  final _shift = ValueNotifier<double>(0);

  /// 0 at rest, 1 once the sheet is pinned: darkens the hero, fades the top.
  final _progress = ValueNotifier<double>(0);
  int _page = 0;
  bool _hidden = false;

  /// The nav's tab behind the bar: Home, or the Scan & Pay page.
  bool _scanTab = false;

  bool get _locked => widget.pending.isNotEmpty;

  /// The balance block (Figma: 169pt), or the taller steps-to-finish block.
  double get _heroHeight => _locked ? kOpeningHeroHeight : 169;

  /// From the top of the screen to the sheet: status bar + 8, the 44pt
  /// header, 60, the balance block and 60 (Figma, Homepage).
  double _sheetTop(double statusBar) => statusBar + 8 + 44 + 60 + _heroHeight + 60;

  /// The sheet pins right under the status bar.
  static double _pinTop(double statusBar) => statusBar;

  /// How far the page scrolls before the sheet pins.
  double get _travel => _sheetTop(0) - _pinTop(0);

  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
    value: widget.intro ? 0 : 1,
  );

  /// Element [i] of the intro: fades in and rises 18pt, each starting 160ms after the last (GSAP's
  /// `from({y: 18, opacity: 0, stagger: .16, ease: 'power3.out'})`).
  Widget _reveal(int i, Widget child) {
    final a = CurvedAnimation(
      parent: _intro,
      curve: Interval(i * .16, i * .16 + .52, curve: Curves.easeOutCubic),
    );
    return FadeTransition(
      opacity: a,
      child: AnimatedBuilder(
        animation: a,
        builder: (context, child) => Transform.translate(offset: Offset(0, 18 * (1 - a.value)), child: child),
        child: child,
      ),
    );
  }

  /// The assistant's chats live as long as Home.
  late final _buddy = BuddyController(firstName: frostProfile.displayName.trim().split(' ').first);

  /// A card in the chat opens the frost flow it names. Nothing is reported
  /// back yet (null), so the chat adds no note.
  Future<BuddyReturn?> _novaFlow(BuildContext context, BuddyCard card) async {
    switch (card) {
      case BuddyCard.bill || BuddyCard.problem:
        await FrostBillPage.open(context);
      case BuddyCard.bennys:
        await FrostBenePage.open(context);
      case BuddyCard.block:
        await FrostCardDetailsPage.open(context);
      case BuddyCard.balance:
        await FrostAccountDetailsPage.open(context, index: _page, hidden: _hidden);
      case BuddyCard.complaint:
        _toast('Complaints are coming soon');
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    FrostLedger.instance.addListener(_booksChanged);
    if (widget.intro) Future.delayed(const Duration(milliseconds: 250), () => mounted ? _intro.forward() : null);
    _scroll.addListener(() {
      final o = _scroll.offset;
      _shift.value = math.max(0, o - _travel);
      _progress.value = (o / _travel).clamp(0.0, 1.0);
    });
  }

  @override
  void dispose() {
    FrostLedger.instance.removeListener(_booksChanged);
    _buddy.dispose();
    _pages.dispose();
    _scroll.dispose();
    _shift.dispose();
    _progress.dispose();
    _intro.dispose();
    super.dispose();
  }

  /// A flow booked a payment: the balances change.
  void _booksChanged() {
    if (mounted) setState(() {});
  }

  void _toast(String message) => showPNToast(context, message);

  final _nav = FrostNavController();

  /// The Home quick-action cards open the services panel on their own service;
  /// the flow starts from an option in that panel. Other taps go to [_open].
  void _onCard(String name) {
    if (_locked) return _toast(kOpeningLockedToast);
    const cards = {
      'Fund Transfer',
      'Top up',
      'Payments',
      'Card payment',
      'Add money',
      'More', // v2's ⋮: the Hub on the service in the middle
    };
    if (name == 'Beneficiary') return _open('Beneficiaries');
    if (cards.contains(name)) {
      _nav.openService(name);
    } else {
      _open(name);
    }
  }

  /// What a tap in the nav or on the sheet opens. Fund Transfer opens the new
  /// flow; everything else still shows a toast.
  void _open(String name) {
    // Before the account is open only Home and the assistant work.
    if (_locked && name != 'Home' && name != 'Chat') return _toast(kOpeningLockedToast);
    // The nav's Add Money service: a saved card, or a quick amount ("Add ৳500").
    final card = frostSavedCards.where((c) => c.shortLabel.replaceAll('••', '•• ') == name || c.shortLabel == name);
    if (card.isNotEmpty) {
      FrostAddMoneyPage.open(context, cardNo: card.first.no);
      return;
    }
    if (name.startsWith('Add ৳')) {
      final amount = int.tryParse(name.substring(5).replaceAll(',', ''));
      if (amount != null) {
        FrostAddMoneyPage.open(context, amount: amount);
        return;
      }
    }
    // A card on Home ("Card details:1") opens Card details on that card.
    if (name.startsWith('Card details')) {
      FrostCardDetailsPage.open(context, initial: int.tryParse(name.split(':').last) ?? 0);
      return;
    }
    // The graph button under a card ("Card insights:1") opens Card insights on it.
    if (name.startsWith('Card insights')) {
      FrostCardInsightsSheet.open(
        context,
        card: int.tryParse(name.split(':').last) ?? 0,
        hidden: _hidden,
        onPayBill: () => _nav.openService('Card payment'),
      );
      return;
    }
    // Recharge's favourite-number chip ("Recharge:01821445190") opens on the amount.
    if (name.startsWith(kRechargeActPrefix)) {
      final b = frostBenes.find(BeneKind.mobile, name.substring(kRechargeActPrefix.length));
      if (b != null) {
        FrostRechargePage.open(context, to: FrostMobile(b.title, b.number, postpaid: b.postpaid));
        return;
      }
    }
    // A Bill Payment key ("Bill pay:Gas") opens the biller list on that category.
    if (name.startsWith('Bill pay:')) {
      FrostBillPage.open(context, category: name.substring(9));
      return;
    }
    // "<Service> history" from the More panel opens the common history page,
    // already filtered to that service.
    if (name.endsWith(' history')) {
      final svc = name.substring(0, name.length - 8);
      final type = switch (svc) {
        'Fund Transfer' => HType.transfer,
        'Payments' => HType.payment,
        'Add money' => HType.addMoney,
        'Top up' => HType.topUp,
        'Card payment' => HType.card,
        'FDR' => HType.fdr,
        'DPS' => HType.dps,
        _ => null,
      };
      // Fund Transfer's history is what was sent: money out only (the
      // Filter sheet can still switch it).
      FrostHistoryPage.open(
        context,
        type: type,
        direction: type == HType.transfer ? HDirection.outgoing : HDirection.all,
        period: HPeriod.d30,
      );
      return;
    }
    switch (name) {
      case 'Income vs Expense':
        FrostHistoryPage.open(context, period: HPeriod.thisMonth);
      case 'Fixed Deposit' || 'My FDRs' || 'Maturing soon' || 'All your fdrs':
        FrostSavingsHome.open(context, SavingsProduct.fd);
      case 'DPS' || 'My DPS' || 'Installments' || 'Due installments' || 'All your dps':
        FrostSavingsHome.open(context, SavingsProduct.dps);
      case 'Open FDR':
        svPush<void>(context, const FrostSavingsOpenPage(product: SavingsProduct.fd));
      case 'Open DPS':
        svPush<void>(context, const FrostSavingsOpenPage(product: SavingsProduct.dps));
      case 'FDR rates':
        showSvRates(context, SavingsProduct.fd);
      case 'Scan & Pay':
        setState(() => _scanTab = true);
      case 'Home':
        setState(() => _scanTab = false);
      case 'Fund Transfer':
        FrostTransferPage.open(context);
      case 'Beneficiaries':
        FrostBenePage.open(context);
      case 'My bank accounts':
        FrostTransferPage.open(context, title: '$kBrandBankShort accounts');
      case 'Own Accounts':
        FrostTransferPage.open(context, title: 'Own accounts', mode: FrostTransferMode.ownAccounts);
      case 'Other Banks':
        FrostTransferPage.open(context, title: 'Other banks', mode: FrostTransferMode.otherBank);
      case 'MFS Wallets':
        FrostTransferPage.open(context, title: 'MFS wallets', mode: FrostTransferMode.wallet);
      case 'My Number':
        FrostRechargePage.open(context, start: FrostRechargeStart.myNumber);
      case 'Enter Number':
        FrostRechargePage.open(context, start: FrostRechargeStart.newNumber);
      case 'Contacts':
        FrostRechargePage.open(context);
      case kSavedNumbersAct:
        FrostBenePage.open(context, kind: BeneKind.mobile);
      case kAddFavNumberAct:
        FrostBeneAddPage.open(context, kind: BeneKind.mobile, fav: true);
      case 'Add from own bank':
        FrostAddMoneyPage.open(context, source: FrostAddSource.ownBank);
      case 'Add from another bank':
        FrostAddMoneyPage.open(context, source: FrostAddSource.otherBank);
      case 'Saved cards':
        FrostAddMoneyPage.open(context);
      case 'Bill pay':
      case 'Payments':
        FrostBillPage.open(context);
      case 'Chat':
        openNovaSheet(context, controller: _buddy, openFlow: _novaFlow);
      case 'LOAN' || 'Loan':
        _toast('Loan is coming soon');
      default:
        _toast(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        // The keyboard covers the nav panel's lower half; the search box stays in view.
        resizeToAvoidBottomInset: false,
        backgroundColor: PNFrost.canvas,
        body: Stack(
          children: [
            const Positioned.fill(child: _HeroBackground()),
            // The hero fades to the canvas as the sheet rises to its pin.
            Positioned.fill(
              child: IgnorePointer(
                child: ValueListenableBuilder<double>(
                  valueListenable: _progress,
                  builder: (context, p, _) => ColoredBox(color: PNFrost.canvas.withValues(alpha: p)),
                ),
              ),
            ),
            // One scroll for the whole page: the sheet rises with it until its
            // rim pins under the status bar; after that only the sections
            // inside it move, clipped by the rim.
            SingleChildScrollView(
              controller: _scroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: mq.padding.top + 8),
                  // The header and balance scroll away, fading as they go.
                  ValueListenableBuilder<double>(
                    valueListenable: _progress,
                    builder: (context, p, child) => Opacity(opacity: (1 - p * 1.3).clamp(0.0, 1.0), child: child),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _reveal(
                          0,
                          SizedBox(
                            height: 44,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: _Header(
                                onSearch: (from) => FrostSearchPage.open(
                                  context,
                                  from: from,
                                  onTap: _open,
                                  onService: _nav.openService,
                                ),
                                onProfile: () => FrostProfilePage.open(context),
                                onNotifications: () => FrostNotificationsPage.open(context),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 60),
                        _reveal(
                          1,
                          _locked
                              ? OpeningHero(pending: widget.pending, resume: widget.resume!)
                              : _BalancePager(
                            version: widget.version,
                            controller: _pages,
                            page: _page,
                            hidden: _hidden,
                            onPage: (i) => setState(() => _page = i),
                            onToggleHidden: () => setState(() => _hidden = !_hidden),
                            onSwitchAccount: () => FrostAccountDetailsPage.open(context, index: _page, hidden: _hidden),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 60),
                  _reveal(
                    2,
                    _FrostSheet(
                      shift: _shift,
                      bottomInset: mq.padding.bottom,
                      child: FrostSections(
                        locked: _locked,
                        version: widget.version,
                        balance: _accounts[_page].balance,
                        hidden: _hidden,
                        onToggleHidden: () => setState(() => _hidden = !_hidden),
                        onTap: _onCard,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // The Scan tab swaps Home for the Scan & Pay page; the nav stays on top.
            if (_scanTab) Positioned.fill(child: FrostScanPage(onToast: _toast)),
            // The floating nav; More opens the services panel over the page.
            // Keyed: without it the Scan page above would take this slot and the
            // nav would be rebuilt, unhooking it from [_nav].
            Positioned.fill(
              key: const ValueKey('frost-nav'),
              child: _reveal(3, FrostNav(onTap: _open, controller: _nav, scanActive: _scanTab, locked: _locked)),
            ),
            // The status bar's own shade keeps the clock readable over the hero.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: mq.padding.top,
              child: const IgnorePointer(
                child: DecoratedBox(decoration: BoxDecoration(gradient: PNFrost.statusShade)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Background (L0–L2) ──────────────────────────────────────────────────────

class _HeroBackground extends StatelessWidget {
  const _HeroBackground();

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // The hero is Home's main motion: it moves at Medium too and stands still
    // only for the system's Reduce Motion or the app's Off.
    final still =
        View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ||
        PNMotion.level == MotionLevel.off;
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: PNFrost.heroHeight,
          child: MediaQuery(
            data: mq.copyWith(disableAnimations: still),
            child: PNAmbient(style: PNAmbientStyle.hero, palette: PNAmbientPalette.hero),
          ),
        ),
        const Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: PNFrost.heroHeight,
          child: ColoredBox(color: PNFrost.heroFrost),
        ),
        const Positioned(
          top: PNFrost.fadeFrom,
          left: 0,
          right: 0,
          height: PNFrost.fadeTo - PNFrost.fadeFrom,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00040716), PNFrost.canvas],
              ),
            ),
          ),
        ),
        const Positioned(
          top: PNFrost.fadeTo,
          left: 0,
          right: 0,
          bottom: 0,
          child: ColoredBox(color: PNFrost.canvas),
        ),
      ],
    );
  }
}

// ── Glass control on the hero ───────────────────────────────────────────────

/// Black 20% under a faint white sheen, with a white rim. No backdrop blur:
/// the hero under it is already soft, so a blur wouldn't show.
class _ControlSurface extends StatelessWidget {
  const _ControlSurface({required this.radius, required this.child, this.fill = const Color(0x0AFFFFFF)});

  final BorderRadius radius;
  final Widget child;
  final Color fill;

  @override
  // Same look as the card tile actions: white 4% with the soft glass rim.
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: FrostPillRim(radius: radius.topLeft.x),
    child: DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: radius),
      child: child,
    ),
  );
}

/// The header's search bar and bell: white 12% (40% of the reference's 30%).
const _headerFill = Color(0x1FFFFFFF);

class _Header extends StatelessWidget {
  const _Header({required this.onSearch, required this.onProfile, required this.onNotifications});

  /// Opens the full-page search; given the bar's place on screen, which the search bar flies from.
  final ValueChanged<Rect> onSearch;
  final VoidCallback onProfile;
  final VoidCallback onNotifications;

  @override
  Widget build(BuildContext context) {
    // Iconsax outline icons (assets/home_frost/iconsax), tinted to the text.
    Widget circle(String icon, String label, VoidCallback onTap) => PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox.square(
        dimension: PNFrost.controlSize,
        child: _ControlSurface(
          radius: BorderRadius.circular(PNFrost.controlSize / 2),
          fill: _headerFill,
          child: Center(
            child: SvgPicture.asset(
              'assets/home_frost/iconsax/$icon.svg',
              width: 20,
              height: 20,
              colorFilter: const ColorFilter.mode(PNFrost.text, BlendMode.srcIn),
            ),
          ),
        ),
      ),
    );

    // Profile photo | search bar (opens the full-page search) | bell.
    return Row(
      children: [
        PNPressable(
          onTap: onProfile,
          semanticLabel: 'Profile',
          // My Profile's photo (initials once it's removed).
          child: ListenableBuilder(
            listenable: frostProfile,
            builder: (_, _) => FrostAvatar(
              photo: frostProfile.photo,
              initials: frostProfile.initials,
              size: PNFrost.controlSize,
              ring: false,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Builder(
            builder: (context) => PNPressable(
              onTap: () {
                final box = context.findRenderObject()! as RenderBox;
                onSearch(box.localToGlobal(Offset.zero) & box.size);
              },
              semanticLabel: 'Search',
              child: SizedBox(
                height: PNFrost.controlSize,
                child: _ControlSurface(
                  radius: BorderRadius.circular(PNFrost.controlSize / 2),
                  fill: _headerFill,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        SvgPicture.asset(
                          'assets/home_frost/iconsax/search-normal.svg',
                          width: 20,
                          height: 20,
                          colorFilter: const ColorFilter.mode(PNFrost.textSoft, BlendMode.srcIn),
                        ),
                        const SizedBox(width: 8),
                        Text('Search', style: PNFrost.style(14, FontWeight.w400, color: PNFrost.textSoft)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // The bell, with the unread count on it.
        ListenableBuilder(
          listenable: FrostNoticeStore.instance,
          builder: (_, _) {
            final unread = FrostNoticeStore.instance.unread;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                circle('notification', 'Notifications', onNotifications),
                if (unread > 0)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: IgnorePointer(
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 18),
                        height: 18,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF4C7DFF),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: PNFrost.canvas, width: 2),
                        ),
                        child: Text('$unread', style: PNFrost.style(10, FontWeight.w700)),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

// ── Balance pager ───────────────────────────────────────────────────────────

class _BalancePager extends StatelessWidget {
  const _BalancePager({
    required this.version,
    required this.controller,
    required this.page,
    required this.hidden,
    required this.onPage,
    required this.onToggleHidden,
    required this.onSwitchAccount,
  });

  final FrostHomeVersion version;
  final PageController controller;
  final int page;
  final bool hidden;
  final ValueChanged<int> onPage;
  final VoidCallback onToggleHidden;
  final VoidCallback onSwitchAccount;

  @override
  Widget build(BuildContext context) {
    // Figma: the account chip, the label and the amount are 123pt; 40 under
    // them the page dots (6pt): 169 in all.
    return SizedBox(
      height: 169,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: controller,
              itemCount: _accounts.length,
              onPageChanged: onPage,
              itemBuilder: (context, i) {
                final a = _accounts[i];
                if (version == FrostHomeVersion.v2) return _accountV2(a);
                // The chip, the label and the amount are one button: a tap
                // anywhere on them opens Account details. The eye in the
                // chip keeps its own tap (hide / show).
                return Align(
                  alignment: Alignment.topCenter,
                  // 48 in from the 16pt gutter on each side: 274pt at most.
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16 + 48),
                    child: PNPressable(
                      onTap: onSwitchAccount,
                      scale: .98,
                      semanticLabel: '${a.name} account details',
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _AccountChip(
                            mask: a.mask,
                            name: a.name,
                            hidden: hidden,
                            onToggleHidden: onToggleHidden,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Available Balance',
                            style: PNFrost.style(16, FontWeight.w500, color: PNFrost.textGrey, height: 19 / 16),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              hidden ? '৳ ••••••' : pnTaka(a.balance),
                              style: PNFrost.style(40, FontWeight.w700, height: 1.2),
                              // The ৳ comes from another font; without this its line is 4pt taller than Figma's 48.
                              strutStyle: const StrutStyle(
                                fontFamily: PNFrost.font,
                                fontSize: 40,
                                height: 1.2,
                                forceStrutHeight: true,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: version == FrostHomeVersion.v2 ? 24 : 40),
          Semantics(
            label: 'Account ${page + 1} of ${_accounts.length}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _accounts.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  AnimatedContainer(
                    duration: PNMotion.base,
                    curve: PNMotion.press,
                    width: i == page ? 29 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == page ? PNFrost.text : const Color(0x66FFFFFF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

extension on _BalancePager {
  /// v2: "Smart Savers ...4135", the amount with a small ৳ (tap to hide), and
  /// "Balance" under it, centred (reference, Dec 2026).
  Widget _accountV2(({String mask, String name, double balance}) a) {
    final last4 = a.mask.substring(a.mask.length - 4);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        PNPressable(
          onTap: onSwitchAccount,
          semanticLabel: '${a.name} account details',
          child: Text('${a.name} ...$last4', style: PNFrost.style(16, FontWeight.w600, height: 1.25)),
        ),
        const SizedBox(height: 8),
        PNPressable(
          onTap: onToggleHidden,
          semanticLabel: hidden ? 'Show balance' : 'Hide balance',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16 + 48),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '৳', style: PNFrost.style(24, FontWeight.w500)),
                    TextSpan(
                      text: hidden ? '••••••' : pnTaka(a.balance, symbol: false),
                      style: PNFrost.style(44, FontWeight.w600),
                    ),
                  ],
                ),
                strutStyle: const StrutStyle(
                  fontFamily: PNFrost.font,
                  fontSize: 44,
                  height: 1.2,
                  forceStrutHeight: true,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text('Balance', style: PNFrost.style(16, FontWeight.w400, color: PNFrost.textGrey, height: 1.2)),
      ],
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip({
    required this.mask,
    required this.name,
    required this.hidden,
    required this.onToggleHidden,
  });

  final String mask;
  final String name;
  final bool hidden;
  final VoidCallback onToggleHidden;

  @override
  Widget build(BuildContext context) {
    return _ControlSurface(
      radius: BorderRadius.circular(12),
      child: SizedBox(
        height: 36,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The name part is not a button of its own: the whole balance
            // block around the chip opens Account details.
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(mask, style: PNFrost.style(12, FontWeight.w500)),
                  const SizedBox(width: 6),
                  Text(
                    name,
                    style: PNFrost.style(
                      12,
                      FontWeight.w400,
                      color: PNFrost.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            PNPressable(
              onTap: onToggleHidden,
              semanticLabel: hidden ? 'Show balance' : 'Hide balance',
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
                child: HugeIcon(
                  icon: hidden ? HugeIcons.strokeRoundedViewOff : HugeIcons.strokeRoundedView,
                  size: 20,
                  color: PNFrost.text,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Sheet (L4) ──────────────────────────────────────────────────────────────

/// The sheet. Its frame (fill, glow and rim) is held [shift] pt down from
/// where the scroll puts it, so it stays pinned while the page keeps
/// scrolling; the sections inside scroll normally and are clipped to the
/// frame, so they slide under the rim.
class _FrostSheet extends StatelessWidget {
  const _FrostSheet({required this.shift, required this.child, required this.bottomInset});

  final ValueListenable<double> shift;
  final Widget child;
  final double bottomInset;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(child: CustomPaint(painter: _SheetPainter(shift))),
      ClipPath(
        clipper: _SheetClip(shift),
        child: Padding(
          padding: EdgeInsets.fromLTRB(0, 32, 0, 40 + bottomInset + 72), // + the floating nav
          child: child,
        ),
      ),
    ],
  );
}

/// The sheet's shape, [top] pt down: rounded top corners, open at the bottom.
Path _sheetShape(double w, double top, double bottom) {
  const r = PNFrost.sheetRadius;
  return Path()
    ..moveTo(0, bottom)
    ..lineTo(0, top + r)
    ..arcToPoint(Offset(r, top), radius: const Radius.circular(r))
    ..lineTo(w - r, top)
    ..arcToPoint(Offset(w, top + r), radius: const Radius.circular(r))
    ..lineTo(w, bottom)
    ..close();
}

class _SheetClip extends CustomClipper<Path> {
  _SheetClip(this.shift) : super(reclip: shift);

  final ValueListenable<double> shift;

  /// The sections stop this far under the rim, so they never touch it.
  static const double gap = 16;

  @override
  Path getClip(Size size) => _sheetShape(size.width, shift.value + gap, size.height);

  @override
  bool shouldReclip(_SheetClip old) => old.shift != shift;
}

class _SheetPainter extends CustomPainter {
  _SheetPainter(this.shift) : super(repaint: shift);

  final ValueListenable<double> shift;

  /// Painted past the bottom so an overscroll bounce shows sheet, not canvas.
  static const double _overhang = 1200;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(0, shift.value);
    const r = PNFrost.sheetRadius;
    final w = size.width;
    final h = size.height - shift.value + _overhang;
    final shape = Path()
      ..moveTo(0, h)
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: const Radius.circular(r))
      ..lineTo(w, h)
      ..close();
    final bounds = Rect.fromLTWH(0, 0, w, h);

    canvas.drawPath(shape, Paint()..color = PNFrost.sheetFill);
    canvas.drawPath(shape, Paint()..shader = PNFrost.sheetShade.createShader(bounds));
    canvas.drawPath(shape, Paint()..color = PNFrost.sheetPlate);

    // Tint glow, 519pt down the sheet (Figma).
    canvas.save();
    canvas.clipPath(shape);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(w / 2 - 15.5, 519 + 75), width: 445, height: 150),
      Paint()
        ..color = PNFrost.sheetGlow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, PNFrost.sheetGlowBlur),
    );
    canvas.restore();

    // The rim: the top edge and corners, fading out down the sides.
    const fade = r + 24;
    final rim = Path()
      ..moveTo(.5, fade)
      ..lineTo(.5, r)
      ..arcToPoint(const Offset(r, .5), radius: const Radius.circular(r - .5))
      ..lineTo(w - r, .5)
      ..arcToPoint(Offset(w - .5, r), radius: const Radius.circular(r - .5))
      ..lineTo(w - .5, fade);
    canvas.drawPath(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [PNFrost.sheetRim, PNFrost.sheetRim.withValues(alpha: 0)],
          stops: const [r / fade * .5, 1],
        ).createShader(Rect.fromLTWH(0, 0, w, fade)),
    );
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.shift != shift;
}
