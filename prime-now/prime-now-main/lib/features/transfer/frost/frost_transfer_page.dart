import 'package:flutter/material.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../beneficiary/frost_bene_data.dart';
import '../../beneficiary/frost_bene_page.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';
import 'frost_amount_step.dart';
import 'frost_bank_directory.dart';
import 'frost_done_step.dart';
import 'frost_flow_shell.dart';
import 'frost_other_steps.dart';
import 'frost_review_step.dart';
import 'frost_save_bene_sheet.dart';
import 'frost_transfer_data.dart';
import 'frost_transfer_money.dart';
import 'frost_verify_sheet.dart';
import 'frost_who_step.dart';
import '../qr_scanner.dart';

/// Which hub key opened the flow.
enum FrostTransferMode { own, ownAccounts, otherBank, wallet }

enum _Step { method, bank, details, wallet, who, account, amount, review, done }

/// Fund Transfer in the frost look (Figma "Selise Banking App" › Fund transfer).
///
/// Own bank (NCC Bank accounts): Who (favourites or saved; or a whole number typed / scanned → name looked up, optional note and save as beneficiary with a nickname) → How much (send from, note, schedule) → Review → Verify (also saves) → Done.
/// Own accounts: To which account → How much (send from, note, schedule) → Review → Verify → Done.
/// Other bank: Method (NPSB/BEFTN/RTGS) → Who (saved or recent; no match → their details, bank from a list) → How much → Review → Verify → Done.
/// Wallet: Wallet → Number → How much → Review → Verify → Done.
class FrostTransferPage extends StatefulWidget {
  const FrostTransferPage({
    super.key,
    this.title = 'My bank accounts',
    this.mode = FrostTransferMode.own,
    this.to,
    this.from,
  });

  final String title;
  final FrostTransferMode mode;

  /// A saved beneficiary: the flow starts at How much?, and their chip at
  /// the head of the trail goes back to where they were picked.
  final FrostPerson? to;

  /// The account the money leaves from, already picked (Account details).
  final FrostAccount? from;

  /// Opens the flow over the current screen.
  static Future<void> open(
    BuildContext context, {
    String title = 'My bank accounts',
    FrostTransferMode mode = FrostTransferMode.own,
    FrostPerson? to,
    FrostAccount? from,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostTransferPage(title: title, mode: mode, to: to, from: from),
        transitionsBuilder: (_, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<FrostTransferPage> createState() => _FrostTransferPageState();
}

class _FrostTransferPageState extends State<FrostTransferPage> {
  late FrostTransferMode _mode = widget.mode;
  late _Step _step = _path.first;
  late FrostPerson? _to = widget.to;
  FrostInst? _bank, _wallet;
  final _acct = TextEditingController(), _name = TextEditingController(), _number = TextEditingController();
  String _branch = frostBranches.first;

  /// Other banks: the branch, typed on the details step.
  FrostBranch? _otherBranch;
  FrostMethod? _method;

  /// Own or other bank: sending to a new beneficiary, whose details come before the amount.
  bool _newAcct = false;
  int _amount = 0;
  late FrostAccount? _from = widget.from;

  /// Own Accounts: the account the money goes to.
  FrostAccount? _toAccount;
  FrostSchedule? _schedule;
  String _note = '';

  /// NCC Bank accounts: the account a typed or scanned number resolved to on
  /// To whom?, and, if asked, the nickname to save them under after the code.
  FrostPerson? _found;
  FrostSaveAs? _saveAs;

  /// Saved on this transfer: shown on Done instead of the save offer.
  FrostSaveAs? _savedAs;

  /// The beneficiary to save goes with this transfer only while it's to [_found].
  FrostSaveAs? get _pendingSave => _found != null && _to?.account == _found!.account ? _saveAs : null;
  String _ref = '';
  DateTime _when = DateTime.now();

  List<_Step> get _path => widget.to != null ? const [_Step.amount, _Step.review] : _newPath;

  List<_Step> get _newPath => switch (_mode) {
    FrostTransferMode.own =>
      _newAcct ? const [_Step.who, _Step.details, _Step.amount, _Step.review] : const [_Step.who, _Step.amount, _Step.review],
    FrostTransferMode.ownAccounts => const [_Step.account, _Step.amount, _Step.review],
    FrostTransferMode.otherBank => _newAcct
        ? const [_Step.method, _Step.who, _Step.bank, _Step.details, _Step.amount, _Step.review]
        : const [_Step.method, _Step.who, _Step.amount, _Step.review],
    FrostTransferMode.wallet => _newAcct
        ? const [_Step.wallet, _Step.who, _Step.details, _Step.amount, _Step.review]
        : const [_Step.wallet, _Step.who, _Step.amount, _Step.review],
  };

  int _fee(int amount) =>
      _method == FrostMethod.beftn && _mode == FrostTransferMode.otherBank ? 0 : (_to?.fee(amount) ?? transferFee(amount));
  int get _need => _amount + _fee(_amount);
  bool get _canReview => _amount > 0 && _from != null && _need <= _from!.balance;
  bool get _detailsOk =>
      _name.text.trim().isNotEmpty &&
      (_mode == FrostTransferMode.wallet
          ? _numberOk
          : _bank != null && _acct.text.length >= 10 && (_mode == FrostTransferMode.own || _otherBranch != null));
  bool get _numberOk => RegExp(r'^01[3-9]\d{8}$').hasMatch(_number.text);

  @override
  void dispose() {
    _acct.dispose();
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() {
    final i = _path.indexOf(_step);
    if (_step == _Step.done || i <= 0) {
      Navigator.of(context).pop();
    } else {
      _go(_path[i - 1]);
    }
  }

  void _toAmount(FrostPerson p) {
    _to = p;
    _go(_Step.amount);
  }

  /// "Manage" from Who: Beneficiaries opens on this transfer's tab, and one
  /// added there comes straight back here, picked, on to the amount.
  Future<void> _manageBenes() async {
    final kind = switch (_mode) {
      FrostTransferMode.otherBank => BeneKind.otherBank,
      FrostTransferMode.wallet => BeneKind.wallet,
      _ => BeneKind.own,
    };
    final b = await FrostBenePage.open(context, kind: kind, forFlow: true);
    if (!mounted) return;
    if (b == null || b.kind != kind) return setState(() {});
    final p = b.person;
    if (_mode == FrostTransferMode.wallet) {
      final w = frostWallets.where((x) => x.name == p.bank).firstOrNull;
      if (w == null) return setState(() {});
      _wallet = w;
    }
    _newAcct = false;
    _toAmount(p);
  }

  /// "Add" from Who, the typed number or name carried over: our own bank is
  /// filled in; other banks pick theirs on the same step.
  void _addNew(String typed) {
    final digits = typed.replaceAll(RegExp(r'\D'), '');
    (_mode == FrostTransferMode.wallet ? _number : _acct).text = digits;
    _name.text = digits.isEmpty ? typed : '';
    _newAcct = true;
    _bank = _mode == FrostTransferMode.own ? const FrostInst(kBrandBankShort, 'NC', Color(0xFF1E4E9C)) : null;
    _otherBranch = null;
    _go(_mode == FrostTransferMode.otherBank ? _Step.bank : _Step.details);
  }

  /// Scan QR: fills the number, the name and (other banks) the bank it names.
  Future<void> _scanQr() async {
    final q = await showQrScanner(context);
    if (q == null || !mounted) return;
    setState(() {
      (_mode == FrostTransferMode.wallet ? _number : _acct).text = q.account.replaceAll(RegExp(r'\D'), '');
      final n = q.name;
      if (n != null) _name.text = n.split(' ').map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase()).join(' ');
      if (_mode == FrostTransferMode.otherBank) {
        final scanned = frostAllBanks.where((b) => b.name == q.bank).firstOrNull;
        if (scanned != null && scanned != _bank) _otherBranch = null;
        _bank = scanned ?? _bank;
      }
    });
  }

  /// Scan cheque: number, bank and branch as printed on it.
  void _scanCheque() {
    // shortcut: a demo cheque until the cheque OCR exists; wire the scanner here.
    setState(() {
      _acct.text = '1501009988223344';
      _branch = frostBranches[1];
      if (_mode != FrostTransferMode.own) {
        _bank = frostAllBanks.firstWhere((b) => b.name == 'Dhaka Bank');
        _otherBranch = frostBranchesOf(_bank!).firstWhere((b) => b.name == 'Motijheel', orElse: () => frostBranchesOf(_bank!).first);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Filled in from the cheque')));
  }

  void _pickAccount(FrostAccount a) {
    _toAccount = a;
    if (_from?.no == a.no) _from = null; // can't send from the account it goes to
    _toAmount(FrostPerson(name: a.name, short: a.name, account: a.no));
  }

  Future<void> _pickSpeed() async {
    final v = await showModalBottomSheet<FrostMethod>(
      context: context,
      backgroundColor: const Color(0xFF0E1533),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('How fast?', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              for (final m in FrostMethod.values) ...[
                FrostMethodOption(m, selected: m == _method, onTap: () => Navigator.pop(c, m)),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (v != null) setState(() => _method = v);
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context);
    if (ok != true || !mounted) return;
    setState(() {
      _when = DateTime.now();
      _ref = 'TRX${_when.millisecondsSinceEpoch % 10000000000}';
      _book();
      _saveBene();
      _step = _Step.done;
    });
  }

  /// The one code also saves the new NCC account, under its nickname, when
  /// Save beneficiary was set on To whom?.
  void _saveBene() {
    final s = _pendingSave, to = _to;
    if (s == null || to == null) return;
    if (frostBenes.find(BeneKind.own, to.account) == null) {
      frostBenes.add(
        FrostBene(id: 'new', kind: BeneKind.own, name: to.name, number: to.account, nickname: s.nickname, photo: to.photo, fav: s.fav),
      );
    }
    _savedAs = s;
    _saveAs = null;
  }

  /// The sent money leaves the books: the account is debited and the History
  /// gets the row (and an own-account transfer credits the other account).
  void _book() {
    final to = _to, from = _from;
    if (to == null || from == null) return;
    final own = _mode == FrostTransferMode.own || _mode == FrostTransferMode.ownAccounts;
    final last4 = to.account.length >= 4 ? to.account.substring(to.account.length - 4) : to.account;
    final method = switch (_mode) {
      FrostTransferMode.wallet => HMethod.wallet,
      FrostTransferMode.otherBank => switch (_method) {
        FrostMethod.beftn => HMethod.beftn,
        _ => HMethod.npsb,
      },
      _ => to.bank == null ? HMethod.own : HMethod.other,
    };
    final ledger = FrostLedger.instance;
    ledger.pay(
      account: from.no,
      title: to.name,
      sub: 'To ${to.bankName} ••$last4 · ${method.label}',
      amount: _amount,
      type: HType.transfer,
      method: method,
      fee: _fee(_amount),
      bank: to.bank,
      when: _when,
      id: _ref,
    );
    final mine = _toAccount?.no ?? (own ? last4 : null);
    if (mine != null && mine != from.no && frostAccounts.any((a) => a.no == mine)) {
      ledger.receive(
        account: mine,
        title: 'Own transfer',
        sub: 'From ${from.name} ••${from.no}',
        amount: _amount,
        type: HType.transfer,
        when: _when,
        id: '${_ref}C',
      );
    }
  }

  /// "Repeat": the same person, a fresh amount.
  void _repeat() => setState(() {
    _amount = 0;
    _note = '';
    _schedule = null;
    _savedAs = null;
    _step = _Step.amount;
  });

  FrostTrailChip _doneChip(_Step s) {
    final to = _to;
    return switch (s) {
      _Step.method => FrostTrailChip(label: _method!.code, onTap: () => _go(s)),
      _Step.bank => FrostTrailChip(label: _bank!.label, leading: FrostBankMark(_bank!, size: 22), onTap: () => _go(s)),
      _Step.wallet => FrostTrailChip(
        label: _wallet!.name,
        leading: FrostBankMark(_wallet!, size: 22),
        onTap: () => _go(s),
      ),
      _Step.details => FrostTrailChip(
        label: '··${to!.account.substring(to.account.length - 4)}',
        onTap: () => _go(s),
      ),
      // a new beneficiary has no person yet while their details are filled in
      _Step.who when to == null || _step == _Step.details => FrostTrailChip(label: 'New', onTap: () => _go(s)),
      _Step.who => FrostTrailChip(label: to!.short, leading: FrostAvatar(person: to, size: 22), onTap: () => _go(s)),
      _Step.account => FrostTrailChip(label: '··${to!.account}', onTap: () => _go(s)),
      _ => FrostTrailChip(label: '৳${fmtTaka(_amount)}', onTap: () => _go(s)),
    };
  }

  static String _nowLabel(_Step s) => switch (s) {
    _Step.method => 'Method',
    _Step.bank => 'Bank',
    _Step.details => 'Details',
    _Step.wallet => 'Service',
    _Step.who => 'To whom?',
    _Step.account => 'To which?',
    _Step.amount => 'How much?',
    _ => 'Review',
  };

  static String _nextLabel(_Step s) => s == _Step.amount ? 'Amount' : _nowLabel(s);

  @override
  Widget build(BuildContext context) {
    final to = _to;
    if (_step == _Step.done) {
      return FrostDoneStep(
        to: to!,
        from: _from!,
        amount: _amount,
        fee: _fee(_amount),
        reference: _ref,
        when: _when,
        onDone: () => Navigator.of(context).pop(),
        onRepeat: _repeat,
        savedAs: _savedAs?.nickname,
        savedFav: _savedAs?.fav ?? false,
      );
    }
    final path = _path, i = path.indexOf(_step);
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: widget.title,
        closes: i == 0,
        onLeading: _back,
        trail: [
          if (widget.to != null)
            FrostTrailChip(
              label: widget.to!.short,
              leading: FrostAvatar(person: widget.to!, size: 22),
              onTap: () => Navigator.of(context).pop(),
            ),
          for (final s in path.take(i)) _doneChip(s),
          FrostTrailChip.now(label: _nowLabel(_step)),
          for (final s in path.skip(i + 1)) FrostTrailChip.next(label: _nextLabel(s)),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: switch (_step) {
          _Step.details => FrostCta(
            label: 'Add and continue',
            enabled: _detailsOk,
            onTap: () {
              final n = _name.text.trim(), short = n.split(' ').first;
              if (_mode == FrostTransferMode.wallet) {
                return _toAmount(FrostPerson(name: n, short: short, account: _number.text, bank: _wallet!.name, wallet: true));
              }
              final bank = _mode == FrostTransferMode.own ? null : _bank!.name; // null: our own bank, its fee
              _toAmount(FrostPerson(name: n, short: short, account: _acct.text, bank: bank, branch: bank == null ? null : _otherBranch?.text));
            },
          ),
          _Step.who when _found != null => FrostCta(
            label: 'Continue',
            onTap: () {
              _newAcct = false;
              _toAmount(_found!);
            },
          ),
          _Step.amount => FrostCta(label: 'Review', enabled: _canReview, onTap: () => _go(_Step.review)),
          _Step.review => FrostCta(label: 'Confirm & verify', blue: true, onTap: _confirm),
          _ => null,
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.method => FrostMethodStep(
              key: const ValueKey('method'),
              method: _method,
              onPick: (m) {
                _method = m;
                _go(_Step.who);
              },
            ),
            _Step.details when _mode == FrostTransferMode.wallet => FrostWalletDetailsStep(
              key: const ValueKey('wallet-details'),
              wallet: _wallet!,
              number: _number,
              name: _name,
              onChanged: () => setState(() {}),
              onScanQr: _scanQr,
            ),
            _Step.bank => FrostBankPickStep(
              key: const ValueKey('bank'),
              onPick: (b) {
                if (_bank != null && b != _bank) {
                  _otherBranch = null;
                  _acct.clear();
                }
                _bank = b;
                _go(_Step.details);
              },
            ),
            _Step.details => FrostNewPayeeDetailsStep(
              key: const ValueKey('details'),
              bank: _bank,
              account: _acct,
              name: _name,
              branch: _branch,
              onBranch: (b) => setState(() => _branch = b),
              otherBranch: _otherBranch,
              onOtherBranch: (b) => setState(() => _otherBranch = b),
              onChanged: () => setState(() {}),
              onChangeBank: _mode == FrostTransferMode.own ? null : () => _go(_Step.bank),
              onScanQr: _scanQr,
              onScanCheque: _scanCheque,
            ),
            _Step.wallet => FrostMfsPickStep(
              key: const ValueKey('wallet'),
              wallet: _wallet,
              onPick: (w) {
                _wallet = w;
                _go(_Step.who);
              },
            ),
            _Step.who => FrostWhoStep(
              key: const ValueKey('who'),
              onPick: (p) {
                _newAcct = false;
                _found = null;
                _saveAs = null;
                _toAmount(p);
              },
              onAdd: _addNew,
              lookup: _mode == FrostTransferMode.own,
              recentLabel: _mode == FrostTransferMode.own ? 'Favourites' : 'Recent',
              initialQuery: _found?.account ?? '',
              found: _found,
              onFound: (p) => setState(() {
                if (p?.account != _found?.account) _saveAs = null;
                _found = p;
              }),
              note: _note,
              onNote: (n) => setState(() => _note = n),
              saveAs: _saveAs,
              onSaveAs: (s) => setState(() => _saveAs = s),
              saved: switch (_mode) {
                FrostTransferMode.otherBank => [for (final b in frostBenes.ofKind(BeneKind.otherBank)) b.person],
                FrostTransferMode.wallet => [
                  for (final b in frostBenes.ofKind(BeneKind.wallet))
                    if (b.person.bank == _wallet!.name) b.person,
                ],
                _ => frostSaved,
              },
              recent: switch (_mode) {
                FrostTransferMode.otherBank => [for (final b in frostBenes.ofKind(BeneKind.otherBank)) b.person],
                FrostTransferMode.wallet => [
                  for (final b in frostBenes.ofKind(BeneKind.wallet))
                    if (b.person.bank == _wallet!.name) b.person,
                ],
                // NCC Bank accounts: the starred beneficiaries replace Recent.
                _ => [for (final p in frostSaved) if (p.starred) p],
              },
              otherBanks: _mode == FrostTransferMode.otherBank,
              mobile: _mode == FrostTransferMode.wallet,
              onManage: _manageBenes,
            ),
            _Step.account => FrostOwnAccountPickStep(
              key: const ValueKey('account'),
              onPick: _pickAccount,
              except: widget.from?.no,
            ),
            _Step.amount => FrostAmountStep(
              key: const ValueKey('amount'),
              amount: _amount,
              from: _from,
              note: _note,
              fee: _fee,
              onAmount: (v) => setState(() => _amount = v),
              onFrom: (a) => setState(() => _from = a),
              onNote: (n) => setState(() => _note = n),
              exclude: _mode == FrostTransferMode.ownAccounts ? _toAccount : null,
              schedule: _schedule,
              onSchedule: _mode == FrostTransferMode.ownAccounts || _mode == FrostTransferMode.own
                  ? (s) => setState(() => _schedule = s)
                  : null,
            ),
            _ => FrostReviewStep(
              key: const ValueKey('review'),
              to: to!,
              from: _from!,
              amount: _amount,
              note: _note,
              fee: _fee(_amount),
              speed: _mode == FrostTransferMode.otherBank
                  ? (_method ?? FrostMethod.npsb).label
                  : null,
              onSpeed: _mode == FrostTransferMode.otherBank ? _pickSpeed : null,
              schedule: _schedule?.summary,
              saveAs: _pendingSave?.nickname,
              saveFav: _pendingSave?.fav ?? false,
            ),
          },
        ),
      ),
    );
  }
}
