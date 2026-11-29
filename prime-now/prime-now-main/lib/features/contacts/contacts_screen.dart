import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../account/account_sheet.dart' show showAccountSheet;
import '../account/account_state.dart';
import '../addmoney/add_money_data.dart' show AddMoneyBook, MoneySource;
import '../addmoney/add_money_screen.dart';
import '../bills/bill_pay_screen.dart';
import '../bills/bill_data.dart' show OneTimeCard;
import '../dashboard/overlays/home_menu.dart' show GlassMenuRow, showAnchoredMenu;
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../topup/topup_data.dart';
import '../topup/topup_screen.dart';
import '../transactions/data/transactions.dart' show Txn;
import '../transfer/bank_data.dart';
import '../transfer/bank_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/transfer_data.dart';
import '../transfer/transfer_screen.dart';
import '../transfer/who_step.dart' show TransferLabel, transferMatch;
import 'benny_money.dart';
import 'benny_book.dart';
import 'bennys_empty.dart';
import 'bennys_merge.dart';
import 'bennys_ui.dart';
import 'contacts_data.dart';
import 'your_accounts.dart';
import '../business/business_mode.dart' show businessName, inBusiness;
import '../business/business_ui.dart' show initialsOf;
import '../../brand/brand_config.dart';

part 'edit_account_screen.dart';

/// My Bennys: the people the customer pays, each holding any number of saved
/// accounts (bank accounts, wallets, top-up numbers, credit cards), and, at
/// the top, the customer's own accounts and cards.
///
/// One search field: typing filters, and offers "New Benny" for a name or a
/// complete mobile number nobody has. A Benny's page: the money between you,
/// then their accounts by kind; tapping an account opens that module's own
/// flow with the recipient pinned. Adding a Benny or an account is a
/// conversation, every answer its own pinned card beneath the last.
class ContactsScreen extends StatefulWidget {
  const ContactsScreen({
    super.key,
    this.contacts,
    this.fromAccount = '290122309621',
    this.book,
    this.history,
    this.youName = 'Mariah Khatun',
    this.account,
    this.onUpgrade,
    this.now,
    this.bennys,
    this.open,
    this.searchFirst = false,
    this.addNew = false,
  });

  /// The Bennys shared with Home (the widget): their list and pins.
  final BennyBook? bennys;

  /// From the Home widget: open on this Benny's page (with nothing saved,
  /// that's "What do you want to add for …?"), the search, or a new Benny.
  final Contact? open;
  final bool searchFirst;
  final bool addNew;

  /// Defaults to the sample Bennys.
  final List<Contact>? contacts;

  /// The account payments leave from, passed on to the flows.
  final String fromAccount;

  /// The customer's own saved accounts and cards, shared with Add Money.
  final AddMoneyBook? book;

  /// The account's transactions, for the money with each Benny.
  final List<Txn>? history;

  /// The customer, for the You card and page.
  final String youName;

  /// Your account, for its sheet from the You page. Defaults to the sample.
  final AccountState? account;

  /// The upgrade to Regular, as from Home's account sheet. Null: a toast.
  final VoidCallback? onUpgrade;
  final DateTime? now;

  @override
  State<ContactsScreen> createState() => _ContactsScreenState();
}

/// What's being added to a Benny.
enum _AddKind {
  bank('Bank account', '{bank} or any other bank', PNGlyph.bank),
  wallet('Wallet', 'bKash, Nagad and seven more', PNGlyph.phone),
  topup('Top-up number', 'A mobile number to recharge', PNGlyph.zap),
  card('Credit card', 'To pay its bill', PNGlyph.card);

  const _AddKind(this.label, this._about, this.glyph);
  final String label;
  final String _about;
  String get about => Brand.fill(_about);
  final PNGlyph glyph;

  /// Banks and cards are typed numbers; wallets and top-ups mobile numbers.
  bool get typed => this == bank || this == card;
}

enum _AddStep { kind, number, wallet, type, account, bank, branch, name }

/// The add-an-account conversation's answers so far.
class _Adding {
  _AddKind? kind;
  _AddStep step = _AddStep.kind;
  String? number;
  String? bank;
  String? branch;

  /// Looked up for a Prime Bank account, awaiting "Is this the right person?".
  String? candidate;

  /// The bank has no account with that number.
  bool notFound = false;
}

/// A new Benny's answers: whatever was typed in search is answered already.
class _NewBenny {
  _NewBenny({this.name, this.phone, this.partial}) : fromNumber = phone != null || partial != null;
  String? name;
  String? phone;

  /// Digits typed that aren't a whole number yet: already in the number's field.
  final String? partial;

  /// Started from a number: its card comes first.
  final bool fromNumber;

  /// The question open: true for the name, false for the number.
  late bool askingName = name == null && partial == null;
}

class _ContactsScreenState extends State<ContactsScreen> {
  late final List<Contact> _contacts = widget.bennys?.contacts ?? widget.contacts ?? mockContacts();

  /// Demo only: "No Bennys yet" hides the Bennys you started with, so the
  /// empty state shows; anyone added since stays.
  bool _demoEmpty = false;
  late final Set<int> _seedIds;
  List<Contact> get _people => _demoEmpty
      ? [
          for (final c in _contacts)
            if (!_seedIds.contains(c.id)) c,
        ]
      : _contacts;
  late final AddMoneyBook _book = widget.book ?? sampleAddMoneyBook;
  late final DateTime _now = widget.now ?? DateTime.now();
  late final List<Txn> _history = widget.history ?? bennyHistory(_now);
  final _search = TextEditingController();

  /// The open Benny (null: the list).
  Contact? _contact;
  _Adding? _adding;
  _NewBenny? _new;

  /// Your own accounts and cards are open.
  bool _you = false;

  /// Rises into place on the details page after being saved.
  ContactAccount? _justAdded;

  /// What the receipt paid, under the row just added from it.
  int? _justPaid;

  String get _youInitials =>
      widget.youName.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join().toUpperCase();

  @override
  void initState() {
    super.initState();
    // The Bennys you start with, before anyone is added.
    _seedIds = {for (final c in _contacts) c.id};
    _search.addListener(() => setState(() {}));
    _contact = widget.open;
    // Saved from a receipt a moment ago: that row says "Just added".
    if (widget.bennys?.recentlySaved case final s?) {
      _justAdded = s.account;
      _justPaid = s.paid;
    }
    if (widget.addNew) _new = _NewBenny();
  }

  @override
  void dispose() {
    _search.dispose();
    // Home's widget redraws with whatever changed here.
    final b = widget.bennys;
    if (b != null) Future.microtask(b.changed);
    super.dispose();
  }

  bool get _onList => _contact == null && _new == null && !_you;

  /// One level up: a conversation back to where it started, a page back to the list.
  void _back() => setState(() {
    if (_adding != null) {
      _adding = null;
    } else if (_new != null) {
      _new = null;
    } else if (_you) {
      _you = false;
    } else {
      _contact = null;
    }
  });

  Future<void> _push(Widget screen) => Navigator.of(context).push(
    PageRouteBuilder<void>(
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

  // ── Paying from an account ──

  /// Opens the account's own module with this person pinned (see [bennyFlow]).
  void _pay(ContactAccount a) => _push(bennyFlow(_contact!, a, fromAccount: widget.fromAccount));

  // ── Your own accounts ──

  Future<void> _openYours(MoneySource s) async {
    final action = await showYourSource(context, s, holder: widget.youName);
    if (!mounted || action == null) return;
    switch (action) {
      case YourSourceAction.addMoney:
        _push(AddMoneyScreen(book: _book, from: s, toName: widget.youName, toAccount: widget.fromAccount));
      case YourSourceAction.remove:
        _book.remove(s);
        showPNToast(context, 'Removed from your accounts');
    }
  }

  // ── Adding an account ──

  /// The first question not answered yet.
  _AddStep _nextStep(_Adding a) {
    final kind = a.kind;
    if (kind == null) return _AddStep.kind;
    if (a.number == null) return kind.typed ? _AddStep.account : _AddStep.number;
    return switch (kind) {
      _AddKind.wallet => _AddStep.wallet,
      _AddKind.topup => _AddStep.type,
      _ when a.bank == null => _AddStep.bank,
      _AddKind.bank when !isOwnBank(a.bank) && a.branch == null => _AddStep.branch,
      _ => _AddStep.name,
    };
  }

  void _goNext(_Adding a) {
    setState(() => a.step = _nextStep(a));
    // Names can be looked up inside Prime Bank only.
    if (a.step == _AddStep.name && a.kind == _AddKind.bank && isOwnBank(a.bank) && a.candidate == null && !a.notFound) {
      final (number, bank) = (a.number!, a.bank!);
      lookupName(number, bank).then((name) {
        if (mounted && _adding == a && a.step == _AddStep.name && a.number == number && a.bank == bank) {
          setState(() {
            a.candidate = name;
            a.notFound = name == null;
          });
        }
      });
    }
  }

  /// Another kind starts over; the same one carries on where it was.
  void _pickKind(_AddKind k) {
    HapticFeedback.selectionClick();
    final a = _adding ??= _Adding();
    if (a.kind != k) {
      a
        ..kind = k
        ..number = null
        ..bank = null
        ..branch = null
        ..candidate = null
        ..notFound = false;
    }
    _goNext(a);
  }

  void _setNumber(String digits) {
    final a = _adding!;
    if (a.number != digits) {
      a
        ..candidate = null
        ..notFound = false;
    }
    a.number = digits;
    _goNext(a);
  }

  /// A new bank clears its branch (unless its routing number gave one).
  void _setBank(String bank, String? branch) {
    final a = _adding!;
    if (a.bank != bank) {
      a
        ..branch = branch
        ..candidate = null
        ..notFound = false;
    }
    a.bank = bank;
    _goNext(a);
  }

  void _setBranch(String branch) {
    HapticFeedback.selectionClick();
    final a = _adding!..branch = branch;
    _goNext(a);
  }

  void _save(ContactAccount account) {
    final c = _contact!;
    HapticFeedback.mediumImpact();
    setState(() {
      c.accounts.add(account);
      _justAdded = account;
      _justPaid = null;
      _adding = null;
    });
    showPNToast(context, 'Saved to ${c.firstName}');
  }

  void _saveWithName(String holder) {
    final a = _adding!;
    final c = _contact!;
    final typed = holder.trim().toUpperCase();
    final other = typed == c.name.toUpperCase() ? null : typed;
    _save(
      a.kind == _AddKind.card
          ? ContactAccount(
              kind: AccountKind.card,
              title: '${a.bank} credit card',
              number: a.number!,
              branch: a.branch,
              holder: other,
            )
          : ContactAccount(kind: AccountKind.bank, title: a.bank!, number: a.number!, branch: a.branch, holder: other),
    );
  }

  // ── Adding, editing and deleting a Benny ──

  /// "New Benny" (the Add card or +): what was typed is answered, never
  /// asked again; the rest is asked. Nothing typed starts at the name; digits
  /// short of a number start at the number, with them in the field.
  void _startNew(String query) {
    final q = query.trim();
    final number = isNumberQuery(q);
    final phone = number ? contactMobile(q) : null;
    setState(() {
      _new = q.isEmpty
          ? _NewBenny()
          : !number
          ? _NewBenny(name: _titleName(q))
          : phone != null
          ? _NewBenny(phone: phone)
          : _NewBenny(partial: numberDigits(q));
      _search.clear();
    });
  }

  /// "rafiq uddin" → "Rafiq Uddin"; capitals as typed are kept.
  static String _titleName(String s) =>
      s.trim().split(RegExp(r'\s+')).map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');

  void _answerNew({String? name, String? phone}) {
    final n = _new!;
    if (name != null) n.name = name;
    if (phone != null) n.phone = phone;
    if (n.name != null && n.phone != null) return _addContact(n.name!, n.phone!);
    setState(() => n.askingName = n.name == null);
  }

  void _addContact(String name, String phone) {
    final c = Contact(
      id: _contacts.fold(0, (m, x) => x.id > m ? x.id : m) + 1,
      name: name,
      phone: phone,
      color: contactPastels[_contacts.length % contactPastels.length],
    );
    HapticFeedback.mediumImpact();
    setState(() {
      _contacts.add(c);
      _contact = c;
      _new = null;
    });
    showPNToast(context, '${c.firstName} added to your Bennys');
  }

  Future<void> _edit(Contact c) async {
    final r = await showGlassSheet<({String name, String phone, bool delete})>(
      context,
      builder: (_) => _EditSheet(contact: c),
    );
    if (r == null || !mounted) return;
    if (r.delete) return _remove(c);
    setState(() {
      c
        ..name = r.name
        ..phone = r.phone;
    });
    showPNToast(context, 'Saved');
  }

  void _remove(Contact c) {
    setState(() {
      _contacts.remove(c);
      if (_contact == c) _contact = null;
    });
    showPNToast(context, '${c.firstName} deleted');
  }

  /// Long-press on a person: edit, add an account, and delete set apart.
  void _contactMenu(Contact c, Rect at) {
    HapticFeedback.mediumImpact();
    showAnchoredMenu(
      context,
      anchor: at,
      rows: (close) => [
        GlassMenuRow(
          label: 'Edit contact',
          icon: PNGlyph.edit,
          onTap: () {
            close();
            _edit(c);
          },
        ),
        if (widget.bennys case final b?)
          GlassMenuRow(
            label: b.isPinned(c) ? 'Unpin from Home' : 'Pin to Home',
            icon: PNGlyph.star,
            onTap: () {
              close();
              b.togglePin(c);
              showPNToast(context, b.isPinned(c) ? '${c.firstName} pinned to Home' : '${c.firstName} unpinned');
            },
          ),
        GlassMenuRow(
          label: 'Add an account',
          icon: PNGlyph.plus,
          onTap: () {
            close();
            setState(() {
              _contact = c;
              _adding = c.accounts.isEmpty ? null : _Adding();
            });
          },
        ),
      ],
      apart: (close) => [
        GlassMenuRow(
          label: 'Delete contact',
          icon: PNGlyph.trash,
          destructive: true,
          onTap: () async {
            close();
            if (await confirmDeleteContact(context, c) && mounted) _remove(c);
          },
        ),
      ],
    );
  }

  Future<void> _editAccount(ContactAccount a) async {
    final c = _contact!;
    final edited = await Navigator.of(context).push<ContactAccount>(
      MaterialPageRoute(
        builder: (_) => EditAccountScreen(contact: c, account: a),
      ),
    );
    if (edited == null || !mounted) return;
    HapticFeedback.mediumImpact();
    setState(() => c.accounts[c.accounts.indexOf(a)] = edited);
    showPNToast(context, 'Saved');
  }

  /// Long-press on an account: copy its number, edit it, or remove it.
  void _accountMenu(ContactAccount a, Rect at) {
    final c = _contact!;
    HapticFeedback.mediumImpact();
    showAnchoredMenu(
      context,
      anchor: at,
      rows: (close) => [
        GlassMenuRow(
          label: 'Copy number',
          icon: PNGlyph.copy,
          onTap: () {
            close();
            Clipboard.setData(ClipboardData(text: a.number));
            showPNToast(context, 'Number copied');
          },
        ),
        GlassMenuRow(
          label: 'Edit account',
          icon: PNGlyph.edit,
          onTap: () {
            close();
            _editAccount(a);
          },
        ),
        GlassMenuRow(
          label: 'Move to another Benny',
          icon: PNGlyph.arrowRight,
          onTap: () {
            close();
            _move([a], wayLine(a));
          },
        ),
      ],
      apart: (close) => [
        GlassMenuRow(
          label: 'Remove account',
          icon: PNGlyph.trash,
          destructive: true,
          onTap: () async {
            close();
            final ok = await showPNAlert(
              context,
              title: 'Remove ${a.title}?',
              message: '${a.numberLine} will no longer be saved under ${c.firstName}.',
              confirmLabel: 'Remove',
              destructive: true,
            );
            if (ok != true || !mounted) return;
            setState(() => c.accounts.remove(a));
            showPNToast(context, 'Removed from ${c.firstName}');
          },
        ),
      ],
    );
  }

  // ── Merging, moving ──

  /// The list's ⋯: New Benny, Merge Bennys.
  void _listMenu(Rect at) => showAnchoredMenu(
    context,
    anchor: at,
    rows: (close) => [
      GlassMenuRow(
        label: 'New Benny',
        icon: PNGlyph.plus,
        onTap: () {
          close();
          _startNew('');
        },
      ),
      GlassMenuRow(
        label: 'Merge Bennys',
        icon: PNGlyph.user,
        onTap: () {
          close();
          _merge();
        },
      ),
    ],
  );

  /// A Benny's ⋯: edit (rename), favourite, merge, and delete set apart.
  void _pageMenu(Contact p, Rect at) => showAnchoredMenu(
    context,
    anchor: at,
    rows: (close) => [
      GlassMenuRow(
        label: 'Edit contact',
        icon: PNGlyph.edit,
        onTap: () {
          close();
          _edit(p);
        },
      ),
      GlassMenuRow(
        label: p.favourite ? 'Remove from favourites' : 'Add to favourites',
        icon: PNGlyph.star,
        onTap: () {
          close();
          _toggleFavourite(p);
        },
      ),
      GlassMenuRow(
        label: 'Merge with…',
        icon: PNGlyph.users,
        onTap: () {
          close();
          _merge([p]);
        },
      ),
    ],
    apart: (close) => [
      GlassMenuRow(
        label: 'Delete Benny',
        icon: PNGlyph.trash,
        destructive: true,
        onTap: () async {
          close();
          if (!await confirmDeleteContact(context, p) || !mounted) return;
          _remove(p);
        },
      ),
    ],
  );

  /// "Pay {name}": Pick how among all their ways (one way goes straight to it).
  Future<void> _payBenny(Contact p) async {
    final ways = p.ways;
    if (ways.isEmpty) return;
    final a = ways.length == 1 ? ways.single : await _pickWay(p.name, ways);
    if (a == null || !mounted) return;
    _pay(a);
  }

  /// The Benny further down who shares a number with [p] (the earlier one's hint).
  Contact? _twinBelow(Contact p) => _contacts.where((o) => !identical(o, p) && twinOf(o, _contacts) == p).firstOrNull;

  /// Merge Bennys, with [picked] ticked; opens the merged Benny.
  Future<void> _merge([List<Contact> picked = const []]) async {
    final merged = await Navigator.of(context).push<Contact>(
      MaterialPageRoute(
        builder: (_) => MergeBennysScreen(all: _contacts, picked: picked),
      ),
    );
    if (merged == null || !mounted) return;
    setState(() {
      _contact = merged;
      _search.clear();
    });
    showPNToast(context, 'Merged');
  }

  /// Moves [accounts] (an account, or a number with its wallets and top-up)
  /// from the open Benny to another.
  Future<void> _move(List<ContactAccount> accounts, String what) async {
    final from = _contact!;
    final to = await pickOtherBenny(context, all: _contacts, from: from, what: what);
    if (to == null || !mounted) return;
    setState(() {
      for (final a in accounts) {
        from.accounts.remove(a);
        if (!to.accounts.any(a.sameAs)) to.accounts.add(a);
      }
    });
    showPNToast(context, 'Moved to ${to.firstName}');
  }

  void _toggleFavourite(Contact p) {
    HapticFeedback.selectionClick();
    setState(() => p.favourite = !p.favourite);
    showPNToast(context, p.favourite ? '${p.firstName} added to favourites' : '${p.firstName} removed from favourites');
  }

  /// A phone number's "Pick how": each wallet and its top-up.
  Future<void> _pickHow(PhoneLine line) async {
    final a = await _pickWay(phoneGroup(line.number), line.ways);
    if (a != null && mounted) _pay(a);
  }

  /// "Pick how" under [title]: send to a wallet or bank, top up, pay a card.
  Future<ContactAccount?> _pickWay(String title, List<ContactAccount> ways) => showGlassSheet<ContactAccount>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .75),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
              const SizedBox(height: 2),
              Text('Pick how', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              const SizedBox(height: 12),
              for (final w in ways)
                _Pill(
                  leading: accountLogo(w, 30),
                  title: switch (w.kind) {
                    AccountKind.topup => 'Top up',
                    AccountKind.card => 'Pay ${w.cardBank} card',
                    _ => 'Send to ${w.title}',
                  },
                  subtitle: switch (w.kind) {
                    AccountKind.topup => [w.title, ?w.type].join(' · '),
                    _ => w.numberLine,
                  },
                  onTap: () => Navigator.of(ctx).pop(w),
                ),
            ],
          ),
        ),
      );
    },
  );

  /// Long-press on a phone number: copy, move it, or remove it with its wallets and top-up.
  void _phoneMenu(PhoneLine line, Rect at) {
    final c = _contact!;
    HapticFeedback.mediumImpact();
    showAnchoredMenu(
      context,
      anchor: at,
      rows: (close) => [
        GlassMenuRow(
          label: 'Copy number',
          icon: PNGlyph.copy,
          onTap: () {
            close();
            Clipboard.setData(ClipboardData(text: line.number));
            showPNToast(context, 'Number copied');
          },
        ),
        for (final a in line.ways)
          GlassMenuRow(
            label: 'Edit ${wayName(a)}',
            icon: PNGlyph.edit,
            onTap: () {
              close();
              _editAccount(a);
            },
          ),
        GlassMenuRow(
          label: 'Move to another Benny',
          icon: PNGlyph.arrowRight,
          onTap: () {
            close();
            _move(line.ways, '${phoneGroup(line.number)} with ${line.ways.map(wayName).join(', ')}');
          },
        ),
      ],
      apart: (close) => [
        GlassMenuRow(
          label: 'Remove number',
          icon: PNGlyph.trash,
          destructive: true,
          onTap: () async {
            close();
            final ok = await showPNAlert(
              context,
              title: 'Remove ${phoneGroup(line.number)}?',
              message: '${line.ways.map(wayName).join(', ')} will no longer be saved under ${c.firstName}.',
              confirmLabel: 'Remove',
              destructive: true,
            );
            if (ok != true || !mounted) return;
            setState(() => c.accounts.removeWhere(line.ways.contains));
            showPNToast(context, 'Removed from ${c.firstName}');
          },
        ),
      ],
    );
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final adding = _adding;
    return PopScope(
      canPop: _onList,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
            SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: _book,
                builder: (context, _) => Column(
                  children: [
                    _Header(
                      // A conversation closes (✕); a page goes back (‹).
                      back: (_contact != null && adding == null) || _you,
                      onLeading: _onList ? () => Navigator.of(context).maybePop() : _back,
                      onMore: _onList
                          ? _listMenu
                          : _contact != null && adding == null
                          ? (at) => _pageMenu(_contact!, at)
                          : null,
                      // Demo only: hold the title.
                      onTitleHold: _onList ? _demo : null,
                    ),
                    if (_new != null)
                      ..._newBenny(context, _new!)
                    else if (_you)
                      Expanded(
                        child: Stack(
                          children: [
                            YourAccounts(
                              name: widget.youName,
                              initials: _youInitials,
                              book: _book,
                              onOpen: _openYours,
                              onThisAccount: () => showAccountSheet(
                                context,
                                account: widget.account ?? AccountState(),
                                toast: (m) => showPNToast(context, m),
                                onUpgrade: widget.onUpgrade,
                                showAddMoney: false,
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: _AddBar(
                                label: 'Add your account or card',
                                onTap: () => _push(
                                  AddMoneyScreen(
                                    book: _book,
                                    start: AddMoneyStart.saveSource,
                                    toName: widget.youName,
                                    toAccount: widget.fromAccount,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    else if (_contact == null)
                      ..._list(context)
                    else if (adding == null)
                      Expanded(
                        child: Stack(
                          children: [
                            _details(context, _contact!),
                            // Always in reach, however many accounts scroll behind it.
                            if (_contact!.accounts.isNotEmpty)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: _PayBar(
                                  label: 'Pay ${_contact!.firstName}',
                                  onPay: () => _payBenny(_contact!),
                                  onAdd: () => setState(() => _adding = _Adding()),
                                ),
                              ),
                          ],
                        ),
                      )
                    else if (adding.step == _AddStep.bank)
                      Expanded(
                        child: BankStep(
                          key: ValueKey(adding.number),
                          onPick: _setBank,
                          toCard: Column(children: _addCards(adding)),
                        ),
                      )
                    else if (adding.step == _AddStep.branch)
                      Expanded(
                        child: BranchStep(
                          key: ValueKey(adding.bank),
                          bank: adding.bank!,
                          toCard: Column(children: _addCards(adding)),
                          onPick: _setBranch,
                        ),
                      )
                    else
                      ..._addAccount(context, adding),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── The list ──

  Future<void> _demo() => showGlassSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return StatefulBuilder(
        builder: (ctx, setSheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x80F5A524)),
                  ),
                  child: Text(
                    'Demo only',
                    style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
                border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
              ),
              child: MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'No Bennys yet',
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                            ),
                            Text(
                              'The empty state, before anyone is saved',
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      CupertinoSwitch(
                        value: _demoEmpty,
                        activeTrackColor: c.accentWord,
                        onChanged: (v) {
                          setState(() => _demoEmpty = v);
                          setSheet(() {});
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  List<Widget> _list(BuildContext context) {
    final c = context.pn.colors;
    final q = _search.text.trim();
    final found = matchContacts(_people, q);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final number = isNumberQuery(q);
    final full = number ? contactMobile(q) : null;
    // A name can repeat; a number belongs to one Benny.
    final String? add = q.isEmpty
        ? null
        : !number
        ? 'Add “$q”'
        : full != null && found.isEmpty
        ? 'Add ${phoneGroup(full)}'
        : null;
    Widget row(Contact p) {
      return _ContactRow(
        contact: p,
        // No Merge button: the hint lives on their page; merging is in ⋯.
        onTap: () => setState(() {
          _contact = p;
          _search.clear();
        }),
        onLongPress: (at) => _contactMenu(p, at),
      );
    }

    final groups = byFavourite(_people);
    return [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            if (q.isEmpty) ...[
              YouCard(
                name: inBusiness ? businessName : widget.youName,
                initials: inBusiness ? initialsOf(businessName) : _youInitials,
                book: _book,
                onTap: () => setState(() => _you = true),
              ),
              const SizedBox(height: 22),
              if (_people.isEmpty)
                const BennysCompact()
              else ...[
                if (groups.favourites.isNotEmpty) ...[
                  const TransferLabel('Favourites'),
                  for (final p in groups.favourites) row(p),
                  const SizedBox(height: 14),
                ],
                TransferLabel('All Bennys · ${_people.length}'),
                for (final p in groups.rest) row(p),
              ],
            ] else ...[
              if (add != null) _NewBennyCard(title: add, onTap: () => _startNew(q)),
              if (found.isNotEmpty) ...[
                // Partial digits only narrow the list; anything else is set apart.
                if (!number || full != null) const TransferLabel('Already in your Bennys'),
                for (final p in found) row(p),
                if (full != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'This number is already saved, so there’s nothing new to add.',
                      style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
                    ),
                  ),
              ] else if (number && full == null)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: _Empty(
                    title: 'No Benny’s number has ${digitsOf(q)}',
                    line: 'Type the full 11-digit mobile number to add them.',
                    shrink: true,
                  ),
                ),
            ],
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
        child: PNNativeGlass(
          height: 56,
          child: Row(
            children: [
              const SizedBox(width: 16),
              PNIcon(PNGlyph.search, size: 18, color: c.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _search,
                  autofocus: widget.searchFirst,
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                  cursorColor: transferMatch,
                  decoration: InputDecoration.collapsed(
                    hintText: _people.isEmpty ? 'Add a Benny: name or number' : 'Search name or number',
                    hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                  ),
                ),
              ),
              if (q.isNotEmpty)
                PNPressable(
                  onTap: _search.clear,
                  scale: .9,
                  semanticLabel: 'Clear',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                    child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                  ),
                ),
              // Adds with whatever is typed; a number that's saved has nothing new to add.
              Padding(
                padding: const EdgeInsets.only(right: 8),
                // The primary button, round: this bar's one action.
                child: PNPrimaryCircle(
                  icon: PNGlyph.plus,
                  label: 'New Benny',
                  onTap: full != null && found.isNotEmpty ? null : () => _startNew(q),
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  // ── A Benny's page ──

  Widget _details(BuildContext context, Contact p) {
    final c = context.pn.colors;
    // Three sections: phone numbers (one row each, wallets and top-up as
    // badges), bank accounts, credit cards.
    final rows = <Widget>[];
    // Just added (here, or from a receipt): tinted with a tag that fades.
    final paid = _justPaid;
    final note = paid != null ? 'Last paid ${pnTaka(paid, decimals: false).replaceFirst(' ', '')} · just now' : null;
    Widget rise(bool fresh, Object key, Widget row) => fresh
        ? SpringIn(
            key: ValueKey(key),
            child: _JustAdded(note: note, child: row),
          )
        : row;
    void section(String label, List<Widget> items) {
      if (items.isEmpty) return;
      rows
        ..add(const SizedBox(height: 14))
        ..add(TransferLabel(label))
        ..addAll(items);
    }

    section('Phone numbers', [
      for (final line in p.phones)
        rise(
          line.ways.any((a) => identical(a, _justAdded)),
          line.number,
          _PhoneRow(line: line, onTap: () => _pickHow(line), onLongPress: (at) => _phoneMenu(line, at)),
        ),
    ]);
    for (final (label, list) in [('Bank accounts', p.banks), ('Credit cards', p.cards)]) {
      section(label, [
        for (final a in list)
          rise(
            identical(a, _justAdded),
            a,
            _AccountRow(account: a, onTap: () => _pay(a), onLongPress: (at) => _accountMenu(a, at)),
          ),
      ]);
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(
        PNSpace.edge,
        8,
        PNSpace.edge,
        // Room for the last row to clear the docked bar.
        MediaQuery.paddingOf(context).bottom + (p.accounts.isEmpty ? 24 : 84),
      ),
      children: [
        Column(
          children: [
            BennyAvatar(p, size: 76),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Balances the star, so the name stays centred.
                const SizedBox(width: 34),
                Flexible(
                  child: Text(
                    p.name,
                    textAlign: TextAlign.center,
                    style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 22, height: 1.2),
                  ),
                ),
                PNPressable(
                  onTap: () => _toggleFavourite(p),
                  scale: .85,
                  semanticLabel: p.favourite ? 'Remove from favourites' : 'Add to favourites',
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                    child: StarMark(on: p.favourite, size: 20, color: c.textSecondary),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              p.ways.isEmpty ? phoneGroup(p.phone) : '${p.ways.length} way${p.ways.length == 1 ? '' : 's'} to pay',
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
            ),
          ],
        ),
        // Shares a number with someone: a hint, not a button (Merge Bennys is in ⋯).
        if (twinOf(p, _contacts) ?? _twinBelow(p) case final t?) ...[
          const SizedBox(height: 14),
          FlowEmptyLine(
            glyph: PNGlyph.info,
            text: '${t.name} has the same number. If it’s the same person, combine them with Merge Bennys in ⋯.',
          ),
        ],
        if (p.accounts.isEmpty) ...[
          // Nothing saved yet: the first question of adding one is the page.
          const SizedBox(height: 22),
          FlowQuestion(key: const ValueKey('first-add'), title: 'What do you want to add for ${p.firstName}?'),
          const SizedBox(height: 16),
          ..._kindPills(),
        ] else ...[
          const SizedBox(height: 18),
          BennyMoneyCard(
            contact: p,
            money: moneyWith(p, _history, MoneyPeriod.six, _now),
            onOpen: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BennyMoneyScreen(contact: p, history: _history, now: _now),
              ),
            ),
          ),
          ...rows,
          // Few ways yet: shortcuts to add more.
          if (p.ways.length <= 3) ...[
            const SizedBox(height: 14),
            TransferLabel('Add more for ${p.firstName}'),
            // Each kind goes straight into its own steps, as Bank account and Credit card do.
            _AddMoreRow(label: 'Wallet', glyph: PNGlyph.phone, onTap: () => _pickKind(_AddKind.wallet)),
            _AddMoreRow(label: 'Top-up number', glyph: PNGlyph.zap, onTap: () => _pickKind(_AddKind.topup)),
            _AddMoreRow(label: 'Bank account', glyph: PNGlyph.bank, onTap: () => _pickKind(_AddKind.bank)),
            _AddMoreRow(label: 'Credit card', glyph: PNGlyph.card, onTap: () => _pickKind(_AddKind.card)),
          ],
        ],
      ],
    );
  }

  List<Widget> _kindPills() => [
    for (final k in _AddKind.values)
      _Pill(
        leading: PNGlyphMark(svgBody: k.glyph.body, size: 20),
        title: k.label,
        subtitle: k.about,
        onTap: () => _pickKind(k),
      ),
  ];

  // ── Adding an account: every answer its own card, beneath the last ──

  List<Widget> _addCards(_Adding a) {
    final p = _contact!;
    final kind = a.kind;
    final step = a.step;
    return [
      _pinned(
        PinnedCard(
          key: const ValueKey('who'),
          label: 'Adding to',
          leading: BennyAvatar(p, size: 38),
          value: p.name,
          detail: phoneGroup(p.phone),
          // Back to the first question; this card itself never changes.
          onEdit: () => setState(() => a.step = _AddStep.kind),
        ),
      ),
      if (kind != null && step != _AddStep.kind)
        _pinned(
          PinnedCard(
            key: const ValueKey('kind'),
            label: 'Adding',
            leading: GlyphAvatar(kind.glyph),
            value: kind.label,
            onEdit: () => setState(() => a.step = _AddStep.kind),
          ),
        ),
      if (a.number != null && step != _AddStep.number && step != _AddStep.account && step != _AddStep.kind)
        _pinned(
          PinnedCard(
            key: const ValueKey('number'),
            label: switch (kind!) {
              _AddKind.bank => 'Account number',
              _AddKind.card => 'Card number',
              _ => 'Mobile number',
            },
            leading: const GlyphAvatar(PNGlyph.hash),
            value: kind.typed ? group4(a.number!) : phoneGroup(a.number!),
            detail: kind == _AddKind.topup ? '${detectOperator(a.number!)?.label ?? 'Operator'} · detected' : null,
            onEdit: () => setState(() => a.step = kind.typed ? _AddStep.account : _AddStep.number),
          ),
        ),
      if (a.bank != null && step != _AddStep.bank && step.index > _AddStep.account.index)
        _pinned(
          PinnedCard(
            key: const ValueKey('bank'),
            label: 'Bank',
            leading: BankLogo(bank: bankNamed(a.bank!) ?? BankInfo(a.bank!), size: 38),
            value: a.bank!,
            onEdit: () => setState(() => a.step = _AddStep.bank),
          ),
        ),
      if (a.branch != null && step == _AddStep.name)
        _pinned(
          PinnedCard(
            key: const ValueKey('branch'),
            label: 'Branch',
            leading: const GlyphAvatar(PNGlyph.bank),
            value: a.branch!,
            onEdit: () => setState(() => a.step = _AddStep.branch),
          ),
        ),
    ];
  }

  Widget _pinned(Widget card) => Padding(padding: const EdgeInsets.only(bottom: 8), child: card);

  List<Widget> _addAccount(BuildContext context, _Adding a) {
    final p = _contact!;
    final own = a.kind == _AddKind.bank && isOwnBank(a.bank);
    final (String q, String? sub) = switch (a.step) {
      _AddStep.kind => ('What are you adding?', null),
      // Their own number isn't offered where it has nothing left to add; say so.
      _AddStep.number when _taken(a.kind!, p.phone) != null => (
        'Which number?',
        '${p.firstName}’s own number, ${phoneGroup(p.phone)}, ${_taken(a.kind!, p.phone)}. Type a different one.',
      ),
      _AddStep.number => (
        'Which number?',
        a.kind == _AddKind.wallet ? 'A wallet is a mobile number.' : 'The number to recharge.',
      ),
      _AddStep.wallet => ('Which wallet?', _savedWallets(p.walletsFor(a.number!))),
      _AddStep.type => ('Prepaid or postpaid?', 'We’ll remember this for ${phoneGroup(a.number!)}.'),
      _AddStep.account =>
        a.kind == _AddKind.card
            ? ('What’s the card number?', '16 digits.')
            : ('What’s the account number?', '10 to 16 digits.'),
      _AddStep.name when own => ('Is this the right person?', null),
      _AddStep.name when a.kind == _AddKind.card => ('What’s the name on the card?', 'As it’s printed on the card.'),
      _AddStep.name => (
        'What’s the name on it?',
        'As it appears on their ${a.bank} account. Other banks can’t confirm it.',
      ),
      _AddStep.bank || _AddStep.branch => ('', null), // their own pages
    };
    final options = switch (a.step) {
      _AddStep.kind => _kindPills(),
      _AddStep.number => [
        if (_taken(a.kind!, p.phone) == null)
          _Pill(
            leading: PNGlyphMark(svgBody: PNGlyph.phone.body, size: 20),
            title: phoneGroup(p.phone),
            subtitle: '${p.firstName}’s mobile number',
            onTap: () {
              HapticFeedback.selectionClick();
              _setNumber(p.phone);
            },
          ),
      ],
      _AddStep.wallet => [
        // Saved ones stay in the list, faded: a wallet that vanished would look missing.
        for (final w in wallets)
          _Pill(
            leading: WalletMark(w, size: 26),
            title: w,
            added: p.walletsFor(a.number!).contains(w),
            onTap: () => _save(ContactAccount(kind: AccountKind.wallet, title: w, number: a.number!)),
          ),
      ],
      _AddStep.type => [
        for (final (type, about) in [('Prepaid', 'Recharge as you go'), ('Postpaid', 'Pay the monthly bill')])
          _Pill(
            title: type,
            subtitle: about,
            onTap: () => _save(
              ContactAccount(
                kind: AccountKind.topup,
                title: detectOperator(a.number!)?.label ?? 'Operator',
                number: a.number!,
                type: type,
              ),
            ),
          ),
      ],
      _ => const <Widget>[],
    };
    final Widget? panel = switch (a.step) {
      _AddStep.number => _InputPanel(
        key: const ValueKey('number'),
        hint: _taken(a.kind!, p.phone) == null ? 'Or type another mobile number' : 'Mobile number',
        keyboard: TextInputType.phone,
        autofocus: _taken(a.kind!, p.phone) != null,
        initial: a.number == null || a.number == p.phone ? null : a.number,
        valid: (v) => contactMobile(v) != null && _taken(a.kind!, contactMobile(v)!) == null,
        problem: (v) {
          final n = contactMobile(v);
          if (n == null) return _mobileHint(v);
          final taken = _taken(a.kind!, n);
          return taken == null ? null : '${phoneGroup(n)} $taken';
        },
        onDone: (v) => _setNumber(contactMobile(v)!),
      ),
      _AddStep.account when a.kind == _AddKind.card => _InputPanel(
        key: const ValueKey('card'),
        hint: 'Card number',
        keyboard: TextInputType.number,
        autofocus: true,
        group: true,
        initial: a.number == null ? null : group4(a.number!),
        valid: (v) => digitsOf(v).length == 16 && !p.has(digitsOf(v), const {AccountKind.card}),
        problem: (v) => digitsOf(v).isEmpty
            ? null
            : digitsOf(v).length != 16
            ? 'Card numbers are 16 digits (${digitsOf(v).length.clamp(0, 16)}/16)'
            : p.has(digitsOf(v), const {AccountKind.card})
            ? 'This card is already saved under ${p.firstName}'
            : null,
        onDone: (v) => _setNumber(digitsOf(v)),
      ),
      _AddStep.account => _InputPanel(
        key: const ValueKey('account'),
        hint: 'Account number',
        keyboard: TextInputType.number,
        autofocus: true,
        group: true,
        initial: a.number == null ? null : group4(a.number!),
        valid: (v) => digitsOf(v).length >= 10 && digitsOf(v).length <= 16 && !p.has(digitsOf(v), _bankKinds),
        problem: (v) => digitsOf(v).isEmpty
            ? null
            : digitsOf(v).length < 10 || digitsOf(v).length > 16
            ? 'Account numbers are 10–16 digits'
            : p.has(digitsOf(v), _bankKinds)
            ? 'This account is already saved under ${p.firstName}'
            : null,
        onDone: (v) => _setNumber(digitsOf(v)),
      ),
      _AddStep.name when own && a.notFound => NotFoundPanel(
        bank: a.bank!,
        number: a.number!,
        line: 'Check the number with ${p.firstName}.',
        onEditNumber: () => setState(() => a.step = _AddStep.account),
      ),
      _AddStep.name when own => _VerifyPanel(
        name: a.candidate,
        line: '${a.bank} •• ${a.number!.substring(a.number!.length - 4)}',
        onYes: () =>
            _save(ContactAccount(kind: AccountKind.prime, title: a.bank!, number: a.number!, holder: a.candidate)),
        onNo: () => setState(() => a.step = _AddStep.account),
      ),
      _AddStep.name => _InputPanel(
        key: const ValueKey('name'),
        hint: a.kind == _AddKind.card ? 'Card holder’s name' : 'Account holder’s name',
        keyboard: TextInputType.name,
        caps: true,
        autofocus: true,
        initial: p.name.toUpperCase(),
        valid: (v) => v.trim().length >= 2,
        onDone: _saveWithName,
      ),
      _ => null,
    };
    return [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._addCards(a),
              const SizedBox(height: 14),
              FlowQuestion(key: ValueKey(a.step), title: q, subtitle: sub),
              if (options.isNotEmpty) ...[const SizedBox(height: 16), ...options],
            ],
          ),
        ),
      ),
      if (panel != null) FlowPanel(child: panel),
    ];
  }

  static const _bankKinds = {AccountKind.prime, AccountKind.bank};

  /// Why [number] can't be added again as [kind] ("is already added for
  /// top-up"), or null when it can. A wallet number is only used up once all
  /// nine wallets are saved for it.
  String? _taken(_AddKind kind, String number) {
    final p = _contact!;
    return switch (kind) {
      _AddKind.topup when p.has(number, const {AccountKind.topup}) => 'is already added for top-up',
      _AddKind.wallet when p.walletsFor(number).length >= wallets.length => 'is already on all nine wallets',
      _ => null,
    };
  }

  /// "bKash and Nagad are already saved for this number."
  static String? _savedWallets(List<String> saved) => switch (saved.length) {
    0 => null,
    1 => '${saved.single} is already saved for this number.',
    _ => '${saved.take(saved.length - 1).join(', ')} and ${saved.last} are already saved for this number.',
  };

  static String? _mobileHint(String v) {
    final d = numberDigits(v);
    return d.isEmpty || isMobileNumber(d) ? null : 'Mobile numbers are 11 digits (${d.length.clamp(0, 11)}/11)';
  }

  // ── Adding a Benny ──

  List<Widget> _newBenny(BuildContext context, _NewBenny n) {
    final asking = n.askingName;
    final nameCard = n.name != null && !asking
        ? _pinned(
            PinnedCard(
              key: const ValueKey('name'),
              label: 'Name',
              leading: BennyAvatar(
                Contact(
                  id: 0,
                  name: n.name!,
                  phone: '',
                  color: contactPastels[_contacts.length % contactPastels.length],
                ),
                size: 38,
              ),
              value: n.name!,
              onEdit: () => setState(() => n.askingName = true),
            ),
          )
        : null;
    final phoneCard = n.phone != null && asking
        ? _pinned(
            PinnedCard(
              key: const ValueKey('phone'),
              label: 'Mobile number',
              leading: const GlyphAvatar(PNGlyph.phone),
              value: phoneGroup(n.phone!),
              onEdit: () => setState(() => n.askingName = false),
            ),
          )
        : null;
    final first = n.name == null ? '' : Contact(id: 0, name: n.name!, phone: '', color: contactPastels[0]).firstName;
    return [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...n.fromNumber ? [?phoneCard, ?nameCard] : [?nameCard, ?phoneCard],
              const SizedBox(height: 14),
              asking
                  ? const FlowQuestion(
                      key: ValueKey('ask-name'),
                      title: 'What’s their name?',
                      subtitle: 'As you know them.',
                    )
                  : FlowQuestion(
                      key: const ValueKey('ask-phone'),
                      title: first.isEmpty ? 'What’s their mobile number?' : 'What’s $first’s mobile number?',
                      subtitle: 'It finds them in search, and it’s ready for a wallet or a top-up.',
                    ),
            ],
          ),
        ),
      ),
      FlowPanel(
        child: asking
            ? _InputPanel(
                key: const ValueKey('new-name'),
                hint: 'Name',
                keyboard: TextInputType.name,
                words: true,
                autofocus: true,
                initial: n.name,
                valid: (v) => v.trim().length >= 2,
                onDone: (v) => _answerNew(name: v.trim()),
              )
            : _InputPanel(
                key: const ValueKey('new-phone'),
                hint: '01XXX XXXXXX',
                keyboard: TextInputType.phone,
                autofocus: true,
                initial: n.phone ?? n.partial,
                valid: (v) => contactMobile(v) != null && _ownerOf(contactMobile(v)!) == null,
                problem: (v) {
                  final m = contactMobile(v);
                  if (m == null) return _mobileHint(v);
                  final owner = _ownerOf(m);
                  return owner == null ? null : '${phoneGroup(m)} is already saved for ${owner.firstName}';
                },
                onDone: (v) => _answerNew(phone: contactMobile(v)!),
              ),
      ),
    ];
  }

  /// The Benny who already has [phone].
  Contact? _ownerOf(String phone) => _contacts.where((c) => c.phone == phone).firstOrNull;
}

// ───────────────────────────── Pieces ─────────────────────────────

/// Close (or back) on the left, "My Bennys", and ⋯ on the right: New Benny,
/// Import and Merge on the list; Edit and Merge with… on a Benny's page.
class _Header extends StatelessWidget {
  const _Header({required this.back, required this.onLeading, this.onMore, this.onTitleHold});
  final bool back;
  final VoidCallback onLeading;

  /// With the button's place on screen, for the menu.
  final ValueChanged<Rect>? onMore;
  final VoidCallback? onTitleHold;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
    child: SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircleButton(
              icon: back ? PNGlyph.chevronLeft : PNGlyph.close,
              label: back ? 'Back' : 'Close',
              size: 44,
              onTap: onLeading,
            ),
          ),
          if (onTitleHold == null)
            const PNAccentTitle('My', ' Bennys', large: true, onHero: true)
          else
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onLongPress: () {
                HapticFeedback.mediumImpact();
                onTitleHold!();
              },
              child: const PNAccentTitle('My', ' Bennys', large: true, onHero: true),
            ),
          if (onMore != null)
            Align(
              alignment: Alignment.centerRight,
              child: Builder(
                builder: (context) => GlassCircleButton(
                  icon: PNGlyph.more,
                  label: 'More',
                  size: 44,
                  onTap: () {
                    final box = context.findRenderObject()! as RenderBox;
                    onMore!(box.localToGlobal(Offset.zero) & box.size);
                  },
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// A person on the list: initials, name, and their ways to pay as a tiny
/// row of logos. A shared number is mentioned on their page, not here.
class _ContactRow extends StatelessWidget {
  const _ContactRow({required this.contact, required this.onTap, required this.onLongPress});
  final Contact contact;
  final VoidCallback onTap;

  /// With the row's place on screen, for the menu.
  final ValueChanged<Rect> onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      onLongPress: () {
        final box = context.findRenderObject()! as RenderBox;
        onLongPress(box.localToGlobal(Offset.zero) & box.size);
      },
      scale: .98,
      semanticLabel: [contact.name, if (contact.phone.isNotEmpty) phoneGroup(contact.phone)].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            BennyAvatar(contact, size: 46),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  WayIcons(contact),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// A row just added: a green tint and a "Just added" tag that fade after
/// about 2 s, and [note] under it ("Last paid ৳1,000 · just now").
class _JustAdded extends StatelessWidget {
  const _JustAdded({required this.child, this.note});
  final Widget child;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 2600),
      curve: const Interval(.75, 1, curve: Curves.easeOut),
      builder: (_, t, _) => Container(
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: transferMatch.withValues(alpha: .16 * t),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                child,
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(left: 54, bottom: 8),
                    child: Text(note!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  ),
              ],
            ),
            Positioned(
              top: 8,
              right: 26,
              child: Opacity(
                opacity: t,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: transferMatch.withValues(alpha: .22),
                  ),
                  child: Text('Just added', style: PNTypography.caption3Semi.copyWith(color: transferMatch)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Add more for Kamrul": a dashed row that opens adding that kind.
class _AddMoreRow extends StatelessWidget {
  const _AddMoreRow({required this.label, required this.glyph, required this.onTap});
  final String label;
  final PNGlyph glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PNPressable(
        onTap: onTap,
        scale: .98,
        semanticLabel: label,
        child: CustomPaint(
          painter: _DashedRRect(c.textPrimary.withValues(alpha: .3)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                PNIcon(glyph, size: 18, color: c.textSecondary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14)),
                ),
                PNIcon(PNGlyph.plus, size: 16, color: c.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Pay Kamrul" and a round + (add an account), docked under a Benny's page.
class _PayBar extends StatelessWidget {
  const _PayBar({required this.label, required this.onPay, required this.onAdd});
  final String label;
  final VoidCallback onPay;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 6, 16, MediaQuery.paddingOf(context).bottom + 6),
    child: Row(
      children: [
        Expanded(
          child: PNButton(label: label, expand: true, size: PNButtonSize.lg, onPressed: onPay),
        ),
        const SizedBox(width: 10),
        GlassCircleButton(icon: PNGlyph.plus, label: 'Add an account', size: 52, onTap: onAdd),
      ],
    ),
  );
}

/// One of a Benny's phone numbers: the number, then what's saved on it as
/// badges ("bKash", "Nagad", "GP top up"). Tapping it asks how to pay.
class _PhoneRow extends StatelessWidget {
  const _PhoneRow({required this.line, required this.onTap, required this.onLongPress});
  final PhoneLine line;
  final VoidCallback onTap;

  /// With the row's place on screen, for the menu.
  final ValueChanged<Rect> onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      onLongPress: () {
        final box = context.findRenderObject()! as RenderBox;
        onLongPress(box.localToGlobal(Offset.zero) & box.size);
      },
      scale: .98,
      semanticLabel: '${phoneGroup(line.number)}, ${line.ways.map(wayName).join(', ')}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            PNGlassIcon(size: 42, child: PNIcon(PNGlyph.phone, size: 19, color: c.textPrimary)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(phoneGroup(line.number), style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  const SizedBox(height: 5),
                  Wrap(spacing: 5, runSpacing: 4, children: [for (final a in line.ways) WayBadge(a)]),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// A saved account: its logo plate or wallet mark, what it is, its number.
class _AccountRow extends StatelessWidget {
  const _AccountRow({required this.account, required this.onTap, required this.onLongPress});
  final ContactAccount account;
  final VoidCallback onTap;

  /// With the row's place on screen, for the menu.
  final ValueChanged<Rect> onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final line = account.line;
    return PNPressable(
      onTap: onTap,
      onLongPress: () {
        final box = context.findRenderObject()! as RenderBox;
        onLongPress(box.localToGlobal(Offset.zero) & box.size);
      },
      scale: .98,
      semanticLabel: '${account.title}, $line',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            accountLogo(account, 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    wayName(account),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// "Delete “Farhan Kabir”?": asked in the app's alert, from the menu and the edit sheet.
Future<bool> confirmDeleteContact(BuildContext context, Contact c) async =>
    await showPNAlert(
      context,
      title: 'Delete “${c.name}”?',
      message: 'Their saved accounts go with them. Past payments stay in Transactions.',
      confirmLabel: 'Delete',
      destructive: true,
    ) ==
    true;

/// "+ Add an account", docked under a Benny's accounts (or your own).
class _AddBar extends StatelessWidget {
  const _AddBar({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, MediaQuery.paddingOf(context).bottom + 6),
      child: PNPressable(
        onTap: onTap,
        scale: .98,
        semanticLabel: label,
        child: PNNativeGlass(
          height: 56,
          interactive: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PNIcon(PNGlyph.plus, size: 18, color: c.textPrimary),
              const SizedBox(width: 8),
              Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "New Benny · Add “Rafiq Uddin”": at the top of what typing finds, tinted
/// like Transfer's "Send to account number".
class _NewBennyCard extends StatelessWidget {
  const _NewBennyCard({required this.title, required this.onTap});
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: 'New Benny, $title',
      child: PNNativeGlass(
        radius: 20,
        tint: context.pn.colors.accent.withAlpha(0x59),
        interactive: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              const PNGlassIcon(size: 42, child: PNIcon(PNGlyph.plus, size: 20, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'New Benny',
                      style: PNTypography.caption2Medium.copyWith(color: Colors.white.withValues(alpha: .8)),
                    ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 17),
                    ),
                  ],
                ),
              ),
              const PNIcon(PNGlyph.chevronRight, size: 16, color: Colors.white),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DashedRRect extends CustomPainter {
  _DashedRRect(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.75), const Radius.circular(20)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, (d + 5).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}

/// Nothing to show: a line and what to do about it.
class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.line, this.shrink = false});
  final String title;
  final String line;

  /// Inside a scrolling page rather than filling the space.
  final bool shrink;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final body = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          line,
          textAlign: TextAlign.center,
          style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
        ),
      ],
    );
    return shrink
        ? body
        : Center(
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 40), child: body),
          );
  }
}

/// A tap-to-choose glass pill: a mark, a name and, for a choice that needs
/// explaining, one line under it. Drawn by Flutter, like the wallet pills.
class _Pill extends StatelessWidget {
  const _Pill({required this.title, required this.onTap, this.leading, this.subtitle, this.added = false});
  final Widget? leading;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  /// Saved already: faded, marked "Added", and not pickable.
  final bool added;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PNPressable(
        // With nothing to do a PNPressable draws faded: "not available".
        onTap: added ? null : onTap,
        scale: .95,
        semanticLabel: added ? '$title, added' : title,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            color: Colors.white.withValues(alpha: c.isDark ? .08 : .55),
            border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .16 : .7)),
          ),
          child: Row(
            children: [
              if (leading != null) ...[SizedBox(width: 34, child: Center(child: leading)), const SizedBox(width: 12)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14),
                    ),
                    if (subtitle != null)
                      Text(subtitle!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              if (added) Text('Added', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// One typed answer in the bottom panel: a glass field, a hint while it
/// isn't right yet, and Continue once it is.
class _InputPanel extends StatefulWidget {
  const _InputPanel({
    super.key,
    required this.hint,
    required this.keyboard,
    required this.valid,
    required this.onDone,
    this.problem,
    this.initial,
    this.autofocus = false,
    this.caps = false,
    this.words = false,
    this.group = false,
  });

  final String hint;
  final TextInputType keyboard;
  final bool Function(String) valid;
  final String? Function(String)? problem;
  final ValueChanged<String> onDone;
  final String? initial;
  final bool autofocus;

  /// Capitals throughout (names on accounts and cards); [words] capitalises each word.
  final bool caps;
  final bool words;

  /// Digits only, grouped in fours.
  final bool group;

  @override
  State<_InputPanel> createState() => _InputPanelState();
}

class _InputPanelState extends State<_InputPanel> {
  late final _text = TextEditingController(text: widget.initial ?? '');

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _valid => widget.valid(_text.text);

  void _submit() {
    if (_valid) widget.onDone(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final problem = widget.problem?.call(_text.text);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PNNativeGlass(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: TextField(
                controller: _text,
                autofocus: widget.autofocus,
                keyboardType: widget.keyboard,
                textCapitalization: widget.caps
                    ? TextCapitalization.characters
                    : widget.words
                    ? TextCapitalization.words
                    : TextCapitalization.none,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.done,
                inputFormatters: [if (widget.group) _Group4()],
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17, letterSpacing: .5),
                cursorColor: transferMatch,
                decoration: InputDecoration.collapsed(
                  hintText: widget.hint,
                  hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
          ),
        ),
        if (problem != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              problem,
              textAlign: TextAlign.center,
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ),
        const SizedBox(height: 10),
        PNButton(label: 'Continue', expand: true, onPressed: _valid ? _submit : null),
      ],
    );
  }
}

/// Digits only (up to 16), grouped in fours.
class _Group4 extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    var d = digitsOf(value.text);
    if (d.length > 16) d = d.substring(0, 16);
    final text = group4(d);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// "Is this the right person?": the name Prime Bank holds for the account.
class _VerifyPanel extends StatelessWidget {
  const _VerifyPanel({required this.name, required this.line, required this.onYes, required this.onNo});
  final String? name;
  final String line;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    if (name == null) {
      return const SizedBox(height: 96, child: Center(child: CircularProgressIndicator.adaptive()));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(name!, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PNButton(label: 'Yes, save it', expand: true, onPressed: onYes),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PNButton.secondary(label: 'No, edit number', expand: true, onPressed: onNo),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Edit contact": name and mobile number, Save, and Delete contact (asked
/// again in an alert).
class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.contact});
  final Contact contact;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _name = TextEditingController(text: widget.contact.name);
  late final _phone = TextEditingController(text: phoneGroup(widget.contact.phone));

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final phone = contactMobile(_phone.text);
    if (name.length < 2 || phone == null) {
      showPNToast(context, 'A name and an 11-digit mobile number are needed');
      return;
    }
    Navigator.of(context).pop((name: name, phone: phone, delete: false));
  }

  Future<void> _delete() async {
    final c = widget.contact;
    if (!await confirmDeleteContact(context, c) || !mounted) return;
    Navigator.of(context).pop((name: c.name, phone: c.phone, delete: true));
  }

  Widget _field(BuildContext context, String label, TextEditingController text, {bool phone = false}) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PNNativeGlass(
        height: 58,
        overlay: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
              TextField(
                controller: text,
                keyboardType: phone ? TextInputType.phone : TextInputType.name,
                textCapitalization: phone ? TextCapitalization.none : TextCapitalization.words,
                autocorrect: false,
                enableSuggestions: false,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 16),
                cursorColor: transferMatch,
                decoration: InputDecoration.collapsed(hintText: label),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Edit contact', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 14),
        _field(context, 'Name', _name),
        _field(context, 'Mobile', _phone, phone: true),
        const SizedBox(height: 2),
        PNButton(label: 'Save', expand: true, size: PNButtonSize.lg, onPressed: _save),
        const SizedBox(height: 4),
        PNPressable(
          onTap: _delete,
          scale: .97,
          semanticLabel: 'Delete contact',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Delete contact',
              textAlign: TextAlign.center,
              style: PNTypography.caption1Semi.copyWith(color: c.danger, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}

/// [a]'s flow, opened with [c] pinned at its amount step: Transfer for
/// Prime Bank, banks and wallets; Top up; Pay Bill's card. The flows run as
/// they always do from there (security included), except that changing the
/// recipient stays among this person's accounts the flow can pay.
Widget bennyFlow(Contact c, ContactAccount a, {required String fromAccount}) {
  /// The Benny's accounts of [kinds], as the flow's recipients.
  FlowScope<T> scope<T>(Set<AccountKind> kinds, T Function(ContactAccount) value) {
    final fits = [...c.accounts.where((x) => kinds.contains(x.kind))];
    return FlowScope(
      firstName: c.firstName,
      initial: fits.indexWhere((x) => identical(x, a)),
      options: [
        for (final x in fits)
          FlowScopeOption(value: value(x), leading: accountLogo(x, 34), title: x.title, line: x.line),
      ],
    );
  }

  return switch (a.kind) {
    AccountKind.prime || AccountKind.bank || AccountKind.wallet => TransferScreen(
      scope: scope<Favorite>(const {
        AccountKind.prime,
        AccountKind.bank,
        AccountKind.wallet,
      }, (x) => Favorite(name: c.name, account: x.number, bank: x.title, color: c.color, lastAmount: 0)),
      fromAccount: fromAccount,
    ),
    AccountKind.topup => TopUpScreen(
      scope: scope<TopUpPerson>(
        const {AccountKind.topup},
        (x) => TopUpPerson(
          name: c.name,
          number: x.number,
          color: c.color,
          operator: Operator.values.where((o) => o.label == x.title).firstOrNull,
          type: ConnType.values.where((t) => t.label == x.type).firstOrNull,
        ),
      ),
      fromAccount: fromAccount,
    ),
    AccountKind.card => BillPayScreen(
      scope: scope<OneTimeCard>(const {
        AccountKind.card,
      }, (x) => (number: x.number, holder: (x.holder ?? c.name).toUpperCase(), bank: x.cardBank, branch: x.branch)),
      fromAccount: fromAccount,
    ),
  };
}
