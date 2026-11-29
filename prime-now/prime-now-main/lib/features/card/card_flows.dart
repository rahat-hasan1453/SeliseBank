import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../onboarding/card_art.dart';
import '../onboarding/card_questions.dart';
import '../onboarding/onboarding_data.dart' show Activation, CardOrder, MpinOutcome, MpinSetter;
import '../onboarding/onboarding_ui.dart';
import '../settings/security_screen.dart' show showMpinCheck;
import '../settings/settings_data.dart' show SettingsProfile;
import '../settings/settings_screen.dart' show SettingsGroup;
import '../transfer/flow_ui.dart';
import '../transfer/transfer_keypad.dart' show SlideToSend;
import 'card_state.dart';
import '../../brand/brand_config.dart';

/// The card's flows from the buttons under it on Home: Activate, Change Card
/// PIN, Block (temporary or permanent, with a re-issue), Unblock and New Card.
/// Each is one stacking conversation (✕ only), built like Security's.

/// The re-issue fee, fixed.
const reissueFee = 575.0;

/// Why the card is being blocked. Placeholders until the client sends the list.
const tempBlockReasons = ['Travelling abroad', 'Misplaced it', 'Not using it for now', 'Something else'];
const permBlockReasons = ['Lost it', 'It was stolen', 'It’s damaged', 'Someone knows my PIN', 'Something else'];

/// Demo: the typed code that doesn't match the card.
const wrongCardCode = 'AAAAAAAA';

/// What the flows read and change, from Home.
class CardHost {
  const CardHost({
    required this.card,
    required this.account,
    required this.profile,
    required this.onAddMoney,
    this.clock = DateTime.now,
    this.owner,
  });

  final CardController card;
  final AccountState account;
  final SettingsProfile profile;

  /// "Add Money" from the low-balance alert (the flow has closed by then).
  final VoidCallback onAddMoney;
  final DateTime Function() clock;

  /// Whose card it is, when it isn't the parent's own (a child's, from
  /// Family). Change PIN then names them on every line; null reads as before.
  final String? owner;
}

enum CardFlowKind { activate, changePin, block, unblock, newCard }

Route<void> _flowRoute(CardHost host, CardFlowKind kind, {bool viaQr = false}) => CupertinoPageRoute<void>(
  fullscreenDialog: true,
  builder: (_) => ObPage(
    child: CardFlow(host: host, kind: kind, viaQr: viaQr),
  ),
);

/// Opens [kind]. Activate starts on the scanner.
Future<void> openCardFlow(BuildContext context, CardHost host, CardFlowKind kind) {
  final nav = Navigator.of(context);
  if (kind == CardFlowKind.activate) {
    return nav.push(
      PageRouteBuilder<void>(
        transitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => FadeTransition(
          opacity: a,
          child: CardScanner(host: host),
        ),
      ),
    );
  }
  return nav.push(_flowRoute(host, kind));
}

String _date(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

// ── Scan the QR on the card's letter ──

/// "Scan QR": the camera in a rounded frame. A read QR turns the corners
/// green ("Got it"), then the Activate flow takes its place.
class CardScanner extends StatefulWidget {
  const CardScanner({super.key, required this.host});
  final CardHost host;

  @override
  State<CardScanner> createState() => _CardScannerState();
}

class _CardScannerState extends State<CardScanner> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode], autoStart: false);
  CardController get _card => widget.host.card;
  bool _busy = false;
  bool _found = false;
  bool _askedCamera = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_card.cameraOff) {
        _card.setDemo(camera: false);
        _noCamera();
      } else {
        unawaited(_camera.start().catchError((_) {}));
      }
    });
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _typeInstead() => Navigator.of(context).pushReplacement(_flowRoute(widget.host, CardFlowKind.activate));

  Future<void> _noCamera() async {
    if (_askedCamera) return;
    _askedCamera = true;
    final open = await showPNAlert(
      context,
      icon: PNGlyph.camera,
      iconColor: flowAmber,
      title: 'Allow ${Brand.app} to use the camera',
      message: 'It’s turned off for ${Brand.app} in your phone’s Settings.',
      confirmLabel: 'Open phone Settings',
      cancelLabel: 'Type the code instead',
      stacked: true,
    );
    if (!mounted) return;
    if (open == true) showPNToast(context, 'Opens ${Brand.app} in the phone’s Settings');
    if (open == false) _typeInstead();
  }

  Future<void> _read(String raw) async {
    if (_busy || _found) return;
    _busy = true;
    if (_card.failQr) {
      _card.setDemo(qr: false);
      HapticFeedback.heavyImpact();
      final again = await showPNAlert(
        context,
        icon: PNGlyph.alertCircle,
        title: 'This QR isn’t for your card',
        message: 'Scan the QR on the letter that came with your new card.',
        confirmLabel: 'Try again',
        cancelLabel: 'Type the code instead',
        stacked: true,
      );
      if (!mounted) return;
      if (again == false) return _typeInstead();
      // Wait a moment so the same QR, still in view, isn't read straight away.
      await Future<void>.delayed(const Duration(milliseconds: 800));
      _busy = false;
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _found = true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    Navigator.of(context).pushReplacement(_flowRoute(widget.host, CardFlowKind.activate, viaQr: true));
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final white = Colors.white.withValues(alpha: .85);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Padding(
        padding: EdgeInsets.only(top: pad.top + 8, bottom: pad.bottom + 12),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: PNSpace.edge),
              child: Row(
                children: [
                  GlassCircleButton(
                    icon: PNGlyph.close,
                    label: 'Close',
                    size: 44,
                    onTap: () => Navigator.of(context).pop(),
                  ),
                  Expanded(
                    child: Text.rich(
                      const TextSpan(
                        children: [
                          TextSpan(text: 'Scan '),
                          TextSpan(
                            text: 'QR',
                            style: TextStyle(color: PNPalette.lilac),
                          ),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      style: PNTypography.title.copyWith(color: Colors.white, fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      MobileScanner(
                        controller: _camera,
                        onDetect: (cap) {
                          final raw = cap.barcodes.map((b) => b.rawValue).nonNulls.firstOrNull;
                          if (raw != null) _read(raw);
                        },
                        errorBuilder: (context, error) {
                          if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) _noCamera();
                            });
                          }
                          return ColoredBox(
                            color: const Color(0xFF15102A),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Text(
                                  'The camera isn’t available.',
                                  textAlign: TextAlign.center,
                                  style: PNTypography.body.copyWith(color: Colors.white.withValues(alpha: .8)),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      Center(
                        child: SizedBox.square(
                          dimension: 230,
                          child: TweenAnimationBuilder<Color?>(
                            tween: ColorTween(end: _found ? PNPalette.neon : Colors.white),
                            duration: PNMotion.fast,
                            builder: (_, color, _) => CustomPaint(painter: _Brackets(color ?? Colors.white)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                _found ? 'Got it' : 'Point at the QR on the letter that came with your card',
                textAlign: TextAlign.center,
                style: PNTypography.bodySemi.copyWith(color: Colors.white),
              ),
            ),
            const SizedBox(height: 18),
            PNPressable(
              onTap: _found ? null : _typeInstead,
              semanticLabel: 'Type the code instead',
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text('Type the code instead', style: PNTypography.bodySemi.copyWith(color: white)),
              ),
            ),
            // The simulator has no camera: a debug-only stand-in for the letter's QR.
            if (kDebugMode)
              PNPressable(
                onTap: () => _read('primenow://card?activate=K7Q2M9XA'),
                semanticLabel: 'Use the sample card QR',
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text(
                    'Debug: use the sample card QR',
                    style: PNTypography.caption1.copyWith(color: Colors.white.withValues(alpha: .6)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Four white corner brackets.
class _Brackets extends CustomPainter {
  _Brackets(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const len = 34.0, r = 18.0;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final w = size.width, h = size.height;
    Path corner(Offset o, double sx, double sy) => Path()
      ..moveTo(o.dx, o.dy + sy * len)
      ..lineTo(o.dx, o.dy + sy * r)
      ..arcToPoint(Offset(o.dx + sx * r, o.dy), radius: const Radius.circular(r), clockwise: sx * sy > 0)
      ..lineTo(o.dx + sx * len, o.dy);
    canvas
      ..drawPath(corner(Offset.zero, 1, 1), p)
      ..drawPath(corner(Offset(w, 0), -1, 1), p)
      ..drawPath(corner(Offset(0, h), 1, -1), p)
      ..drawPath(corner(Offset(w, h), -1, -1), p);
  }

  @override
  bool shouldRepaint(_Brackets old) => old.color != color;
}

/// 8 letters and numbers, in capitals, a space after the first four.
class CardCodeFormatter extends TextInputFormatter {
  const CardCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var raw = newValue.text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (raw.length > 8) raw = raw.substring(0, 8);
    final t = raw.length > 4 ? '${raw.substring(0, 4)} ${raw.substring(4)}' : raw;
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}

// ── The flows ──

enum _Step {
  code,
  checkCard,
  identity,
  newPin,
  confirmPin,
  type,
  reason,
  wantNew,
  checkBalance,
  cardQ,
  review,
  unblock,
}

class CardFlow extends StatefulWidget {
  const CardFlow({super.key, required this.host, required this.kind, this.viaQr = false});
  final CardHost host;
  final CardFlowKind kind;

  /// Activate: the card was found from the QR (no code to type).
  final bool viaQr;

  @override
  State<CardFlow> createState() => _CardFlowState();
}

class _CardFlowState extends State<CardFlow> {
  CardHost get _h => widget.host;
  CardController get _card => _h.card;

  /// A child's card (from Family): their name, and "Shakir’s card".
  String? get _owner => _h.owner;
  String get _ownerCard => _owner == null ? 'your card' : '$_owner’s card';
  CardFlowKind get _kind => widget.kind;

  /// Something was answered: ✕ asks first.
  late bool _started = widget.viaQr;

  // Activate: the code under the QR, and the card it found.
  String? _code;
  String _redoCode = '';
  bool _cardOk = false;

  // mPIN, then the SMS code.
  bool _mpinOk = false;
  bool _idOk = false;

  // The new card PIN, twice.
  final _setter = MpinSetter.card();

  // Block.
  bool? _permanent;
  String? _reason;
  bool? _wantNew;
  bool _balanceOk = false;
  final _order = CardOrder();
  late final _questions = CardQuestions(
    order: _order,
    livesAt: _h.profile.address,
    onChanged: () => setState(() => _started = true),
  );

  /// Bumped when the code sheet is dismissed after a slide: the slide resets.
  int _slides = 0;
  Timer? _timer;

  bool get _reissue => _kind == CardFlowKind.newCard || (_permanent == true && _wantNew == true);

  @override
  void initState() {
    super.initState();
    _order.reset(name: _h.profile.name.toUpperCase().split(' ').take(2).join(' '));
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrived());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  _Step get _step {
    switch (_kind) {
      case CardFlowKind.activate:
        if (!widget.viaQr && _code == null) return _Step.code;
        if (!_cardOk) return _Step.checkCard;
        if (!_idOk) return _Step.identity;
        return _setter.confirming ? _Step.confirmPin : _Step.newPin;
      case CardFlowKind.changePin:
        if (!_idOk) return _Step.identity;
        return _setter.confirming ? _Step.confirmPin : _Step.newPin;
      case CardFlowKind.block:
        if (_permanent == null) return _Step.type;
        if (_reason == null) return _Step.reason;
        if (_permanent == true) {
          if (_wantNew == null) return _Step.wantNew;
          if (_wantNew == true && !_balanceOk) return _Step.checkBalance;
          if (_wantNew == true && !_order.done) return _Step.cardQ;
        }
        return _Step.review;
      case CardFlowKind.unblock:
        return _Step.unblock;
      case CardFlowKind.newCard:
        if (!_balanceOk) return _Step.checkBalance;
        if (!_order.done) return _Step.cardQ;
        return _Step.review;
    }
  }

  void _go(VoidCallback change) {
    setState(change);
    WidgetsBinding.instance.addPostFrameCallback((_) => _arrived());
  }

  /// A step that does something by itself: the checks run, the sheets open.
  void _arrived() {
    if (!mounted) return;
    switch (_step) {
      case _Step.checkCard:
        _checkCard();
      case _Step.checkBalance:
        _checkBalance();
      case _Step.identity:
        _confirm();
      default:
        break;
    }
  }

  // ── Activate: the card ──

  void _checkCard() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), () async {
      if (!mounted || _step != _Step.checkCard) return;
      if (_code?.replaceAll(' ', '') == wrongCardCode) {
        HapticFeedback.heavyImpact();
        final retry = await showPNAlert(
          context,
          icon: PNGlyph.alertCircle,
          title: 'That code doesn’t match your card',
          message: 'Check the 8 letters and numbers under the QR and try again.',
          confirmLabel: 'Try again',
          cancelLabel: 'Contact support',
          stacked: true,
        );
        if (!mounted) return;
        setState(() {
          _redoCode = _code!;
          _code = null;
        });
        if (retry == false) showPNToast(context, 'Opens Contact support');
        return;
      }
      _go(() => _cardOk = true);
    });
  }

  // ── It's you: the mPIN sheet, then the code sheet ──

  bool _confirming = false;

  Future<void> _confirm() async {
    if (_confirming || _step != _Step.identity) return;
    _confirming = true;
    try {
      if (!_mpinOk) {
        final ok = await showMpinCheck(
          context,
          line: _kind == CardFlowKind.activate ? 'To activate your card' : 'To change $_ownerCard PIN',
          glyph: PNGlyph.card,
        );
        if (ok != true || !mounted) return;
        setState(() => _mpinOk = _started = true);
      }
      final code = await showOtpSheet(context, to: _h.profile.maskedPhone);
      if (code != true || !mounted) return;
      _go(() => _idOk = true);
    } finally {
      _confirming = false;
    }
  }

  // ── The card PIN ──

  void _pinKey(String k) {
    HapticFeedback.selectionClick();
    final full = _setter.key(k);
    setState(() {});
    if (full) Future<void>.delayed(const Duration(milliseconds: 200), _pinEntered);
  }

  void _pinEntered() {
    if (!mounted || _setter.entry.length != _setter.digits) return;
    final out = _setter.submit();
    if (out != MpinOutcome.confirm && out != MpinOutcome.matched) HapticFeedback.heavyImpact();
    if (out == MpinOutcome.matched) {
      _done();
    } else {
      setState(() {});
    }
  }

  // ── Block / New Card: the balance for the fee ──

  void _checkBalance() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1000), () async {
      if (!mounted || _step != _Step.checkBalance) return;
      final low = _card.lowBalance || _h.account.balance < reissueFee;
      if (!low) return _go(() => _balanceOk = true);
      _card.setDemo(balance: false);
      HapticFeedback.heavyImpact();
      final add = await showPNAlert(
        context,
        icon: PNGlyph.alertCircle,
        iconColor: flowAmber,
        title: 'Not enough for a new card',
        message:
            'Your balance is lower than the ৳575 re-issue fee. Add money first, or continue without a new card and '
            'get one later.',
        confirmLabel: 'Add Money',
        cancelLabel: 'Continue without a new card',
        stacked: true,
      );
      if (!mounted) return;
      if (add == true) {
        Navigator.of(context).pop();
        _h.onAddMoney();
        return;
      }
      if (_kind == CardFlowKind.newCard) {
        Navigator.of(context).pop();
        return;
      }
      // Without a new card (or the alert dismissed: the question again).
      setState(() => _wantNew = add == false ? false : null);
    });
  }

  // ── Commit: the code, then done ──

  Future<void> _commit() async {
    final ok = await showOtpSheet(context, to: _h.profile.maskedPhone);
    if (!mounted) return;
    if (ok != true) return setState(() => _slides++);
    _done();
  }

  void _done() {
    final now = _h.clock();
    switch (_kind) {
      case CardFlowKind.activate:
        _card.activate();
      case CardFlowKind.changePin:
        break;
      case CardFlowKind.block:
        _card.block(permanent: _permanent!, reason: _reason!, now: now);
        if (_reissue) _reissueCard(now);
      case CardFlowKind.unblock:
        _card.unblock();
      case CardFlowKind.newCard:
        _reissueCard(now);
    }
    HapticFeedback.mediumImpact();
    Navigator.of(context).pushReplacement(CupertinoPageRoute<void>(builder: (ctx) => ObPage(child: _moment(ctx))));
  }

  void _reissueCard(DateTime now) {
    _h.account.debit(reissueFee);
    _card.reissue(now: now, nameOnCard: _order.nameOnCard, virtual: _order.activation == Activation.now);
  }

  Widget _moment(BuildContext ctx) {
    void home() => Navigator.of(ctx).pop();
    if (_reissue) {
      final virtual = _order.activation == Activation.now;
      return ObMoment(
        topGap: 50,
        top: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Transform.rotate(
            angle: -6 * 3.1415926535 / 180,
            child: PrimeCardArt(design: _order.design, nameOnCard: _order.nameOnCard, width: 150),
          ),
        ),
        title: 'Your new card is',
        accent: 'on its way',
        text:
            'Your replacement card request has been submitted. It arrives in 2–3 working days; ৳575 was taken from '
            'your account. ${virtual ? 'Your virtual card works online now.' : 'Activate it in the app when it arrives.'}',
        extra: _kind == CardFlowKind.block
            ? const InfoLines([(PNGlyph.minusCircle, 'Your old card is blocked for good.')])
            : null,
        button: 'Go to Home',
        onButton: home,
      );
    }
    final (title, accent, text) = switch (_kind) {
      CardFlowKind.activate => ('Your card is', 'active', 'Use it at shops and ATMs with your new PIN.'),
      CardFlowKind.changePin when _owner != null => (
        '$_ownerCard PIN',
        'changed',
        '$_owner uses the new PIN at ATMs and shops from now on.',
      ),
      CardFlowKind.changePin => ('Card PIN', 'changed', 'Use your new PIN at ATMs and shops from now on.'),
      CardFlowKind.unblock => ('Card', 'unblocked', 'It works again at shops, ATMs and online.'),
      _ when _permanent == true => (
        'Card blocked',
        'for good',
        'It can’t be used again. Get a new card anytime from Home.',
      ),
      _ => ('Card', 'blocked', 'Shops, ATMs and online payments are stopped. Unblock it anytime from Home.'),
    };
    return ObMoment(
      top: const ObCheck(),
      title: title,
      accent: accent,
      text: text,
      // A child's card: back to their settings, not Home.
      button: _owner == null ? 'Go to Home' : 'Done',
      onButton: home,
    );
  }

  // ── ✕ ──

  Future<void> _close() async {
    if (_started) {
      final leave = await showPNAlert(
        context,
        title: 'Stop now?',
        message: 'Nothing has changed yet. Your answers won’t be kept.',
        cancelLabel: 'Keep going',
        confirmLabel: 'Leave',
        destructive: true,
      );
      if (leave != true || !mounted) return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  // ── Building ──

  Widget _land(Object key, Widget pin) => KeyedSubtree(key: ValueKey(key), child: pin);

  Widget _debitCard() => _land(
    'card',
    PinnedCard(
      label: _owner == null ? 'Debit card' : '$_owner’s debit card',
      leading: pinGlyph(PNGlyph.card),
      value: 'Ending ${_card.last4}',
      onEdit: null,
      locked: true,
    ),
  );

  List<Widget> _pins() {
    final step = _step;
    return pinsThen([
      if (_kind == CardFlowKind.activate && (widget.viaQr || (_code != null && step != _Step.checkCard)))
        _land(
          'your-card',
          PinnedCard(
            label: 'Your card',
            leading: pinGlyph(PNGlyph.card),
            value: 'Ending ${_card.last4}',
            detail: widget.viaQr ? 'Found from the QR' : 'Code $_code',
            onEdit: widget.viaQr
                ? null
                : () => setState(() {
                    _redoCode = _code!;
                    _code = null;
                    _cardOk = _mpinOk = _idOk = false;
                    _setter.restart();
                  }),
            locked: widget.viaQr,
          ),
        ),
      if (_kind == CardFlowKind.changePin || _kind == CardFlowKind.block || _kind == CardFlowKind.unblock) _debitCard(),
      if (_kind == CardFlowKind.unblock) ...[
        _land(
          'since',
          PinnedCard(
            label: 'Blocked',
            leading: pinGlyph(PNGlyph.minusCircle),
            value: 'Temporary · since ${_date(_card.blockedSince ?? _h.clock())}',
            onEdit: null,
            locked: true,
          ),
        ),
        _land(
          'why',
          PinnedCard(
            label: 'Reason',
            leading: pinGlyph(PNGlyph.messageSquare),
            value: _card.blockReason ?? 'Something else',
            onEdit: null,
            locked: true,
          ),
        ),
      ],
      if (_idOk)
        _land(
          'its-you',
          PinnedCard(
            label: 'It’s you',
            leading: pinGlyph(PNGlyph.shield),
            value: 'mPIN and code checked',
            onEdit: null,
            locked: true,
          ),
        ),
      if (_permanent case final p? when step != _Step.type)
        _land(
          'type',
          PinnedCard(
            label: 'Block',
            leading: pinGlyph(PNGlyph.minusCircle),
            value: p ? 'Permanent' : 'Temporary',
            detail: p ? 'Can’t be used again' : 'Unblock it anytime',
            onEdit: () => setState(() => _permanent = null),
          ),
        ),
      if (_reason case final r? when step != _Step.reason)
        _land(
          'reason',
          PinnedCard(
            label: 'Reason',
            leading: pinGlyph(PNGlyph.messageSquare),
            value: r,
            onEdit: () => setState(() => _reason = null),
          ),
        ),
      if (_permanent == true && _wantNew != null && step != _Step.wantNew)
        _land(
          'want-new',
          PinnedCard(
            label: 'New card',
            leading: pinGlyph(PNGlyph.card),
            value: _wantNew! ? 'Yes, send me a new card' : 'Not now',
            valueTag: _wantNew! ? '৳575' : null,
            detail: _wantNew! ? null : 'You can get one later from Home',
            onEdit: () => setState(() => _wantNew = null),
          ),
        ),
      if (_reissue && _balanceOk) ..._questions.pins(),
    ]);
  }

  (String, String?) get _question => switch (_step) {
    _Step.code => (
      'Enter the code under the QR',
      'It’s on the letter that came with your card: 8 letters and numbers.',
    ),
    _Step.checkCard => ('Checking your card…', null),
    _Step.identity => (
      _kind == CardFlowKind.activate ? 'Confirm it’s you' : 'First, confirm it’s you',
      'Your mPIN, then the code we text you.',
    ),
    _Step.newPin when _owner != null => (
      'Set a new 4-digit PIN for $_owner',
      '$_owner uses it at ATMs and shops. Avoid 1234 or 1111.',
    ),
    _Step.newPin => (
      _kind == CardFlowKind.activate ? 'Set a 4-digit card PIN' : 'Set a new 4-digit card PIN',
      'You’ll use it at ATMs and shops. Avoid 1234 or 1111.',
    ),
    _Step.confirmPin when _owner != null => ('Enter it once more', 'Just to be sure. Then tell $_owner the new PIN.'),
    _Step.confirmPin => ('Enter it once more', 'Just to be sure you’ll remember it.'),
    _Step.type => ('How do you want to block it?', null),
    _Step.reason => ('Why are you blocking it?', 'This helps us understand your request.'),
    _Step.wantNew => ('Want a new card?', 'We’ll send it to you. A ৳575 re-issue fee comes from your account.'),
    _Step.checkBalance => ('Checking your balance…', 'For the ৳575 re-issue fee.'),
    _Step.review => (
      _kind == CardFlowKind.newCard ? 'Ready to order' : 'Ready to block',
      'Tap any answer to change it.',
    ),
    _Step.unblock => ('Unblock your card?', 'Shops, ATMs and online payments work again right away.'),
    _Step.cardQ => ('', null),
  };

  Widget _spinner(String label) => Padding(
    padding: const EdgeInsets.only(top: 40),
    child: Center(
      child: Semantics(
        label: label,
        child: SizedBox.square(
          dimension: 34,
          child: CircularProgressIndicator(strokeWidth: 3, color: context.pn.colors.accentWord),
        ),
      ),
    ),
  );

  List<Widget> _body() {
    final step = _step;
    if (step == _Step.cardQ) return _questions.body(context);
    final (title, sub) = _question;
    return [
      FlowQuestion(
        key: ValueKey(('q', step)),
        title: title,
        subtitle: sub,
        below: step == _Step.identity && _kind == CardFlowKind.changePin
            ? Padding(
                padding: const EdgeInsets.only(top: 12),
                child: InfoLines([
                  (
                    PNGlyph.info,
                    _owner == null
                        ? 'Forgot your PIN? This sets a new one. You won’t need the old one.'
                        : '$_owner forgot the PIN? This sets a new one. You won’t need the old one.',
                  ),
                ]),
              )
            : null,
      ),
      if (step == _Step.checkCard) _spinner('Checking your card'),
      if (step == _Step.checkBalance) _spinner('Checking your balance'),
      if (step == _Step.type) ...[
        const SizedBox(height: 16),
        ChoiceList<bool>(
          key: const ValueKey('type-list'),
          items: const [
            (value: false, title: 'Temporary', line: 'You can unblock your card anytime.', tag: null),
            (
              value: true,
              title: 'Permanent',
              line: 'Your card will be blocked for good and can’t be used again.',
              tag: null,
            ),
          ],
          onPick: (p) => _go(() {
            // A different type: its reasons differ, so the reason clears.
            if (p != _permanent) {
              _reason = null;
              _wantNew = null;
              _balanceOk = false;
            }
            _permanent = p;
            _started = true;
          }),
        ),
      ],
      if (step == _Step.reason) ...[
        const SizedBox(height: 16),
        ChoiceList<String>(
          key: ValueKey(('reasons', _permanent)),
          items: [for (final r in _permanent! ? permBlockReasons : tempBlockReasons) choice(r)],
          onPick: (r) => _go(() => _reason = r),
        ),
      ],
      if (step == _Step.wantNew) ...[
        const SizedBox(height: 16),
        ChoiceList<bool>(
          key: const ValueKey('want-list'),
          items: const [
            (value: true, title: 'Yes, send me a new card', line: null, tag: '৳575'),
            (value: false, title: 'Not now', line: 'You can get one later from Home', tag: null),
          ],
          onPick: (w) => _go(() {
            if (w != _wantNew) _balanceOk = false;
            _wantNew = w;
          }),
        ),
      ],
      if (step == _Step.review && _permanent == true && _kind == CardFlowKind.block) ...[
        const SizedBox(height: 14),
        const InfoLines([(PNGlyph.alertCircle, 'Your card stops working the moment you slide. This can’t be undone.')]),
      ],
    ];
  }

  Widget _feeLine() {
    final c = context.pn.colors;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Re-issue fee', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ),
            Text('৳575', style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'From your account · balance ${pnTaka(_h.account.balance).replaceFirst(' ', '')}',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget? _dock() {
    final step = _step;
    switch (step) {
      case _Step.code:
        return ObField(
          key: ValueKey(('code', _redoCode)),
          hint: 'e.g. K7Q2 M9XA',
          initial: _redoCode,
          keyboard: TextInputType.visiblePassword,
          capitalization: TextCapitalization.characters,
          formatters: const [CardCodeFormatter()],
          valid: (v) => v.replaceAll(' ', '').length == 8,
          onSubmit: (v) => _go(() {
            _code = v;
            _started = true;
          }),
        );
      case _Step.identity:
        return ObDock(primary: 'Continue', onPrimary: _confirm);
      case _Step.newPin || _Step.confirmPin:
        return MpinPad(
          key: ValueKey(('pin', step)),
          digits: 4,
          length: _setter.entry.length,
          message: _setter.message ?? '${_setter.entry.length} of 4 digits',
          bad: _setter.bad,
          shakes: _setter.shakes,
          onKey: _pinKey,
          below: step == _Step.confirmPin
              ? PNTextButton(label: 'Set a different PIN', onTap: () => setState(_setter.restart))
              : null,
        );
      case _Step.cardQ:
        return _questions.dock();
      case _Step.review:
        return FlowPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_reissue) _feeLine(),
              SlideToSend(
                key: ValueKey(('slide', _slides)),
                label: _kind == CardFlowKind.newCard ? 'Slide to pay ৳575' : 'Slide to block',
                onComplete: _commit,
              ),
            ],
          ),
        );
      case _Step.unblock:
        return ObDock(primary: 'Unblock', onPrimary: _commit);
      case _Step.checkCard || _Step.checkBalance || _Step.type || _Step.reason || _Step.wantNew:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    final (title, accent) = switch (_kind) {
      CardFlowKind.activate => ('Activate', ' Card'),
      CardFlowKind.changePin => ('Change', ' Card PIN'),
      CardFlowKind.block => ('Block', ' Card'),
      CardFlowKind.unblock => ('Unblock', ' Card'),
      CardFlowKind.newCard => ('New', ' Card'),
    };
    return Column(
      children: [
        FlowHeader(title: title, accent: accent, onClose: _close),
        Expanded(
          child: ObConversation(
            stepKey: step == _Step.cardQ ? (step, _order.step) : step,
            dock: _dock(),
            children: [..._pins(), ..._body()],
          ),
        ),
      ],
    );
  }
}

// ── Demo ──

/// Press and hold the logo while the card is out: the card's state, and the
/// next attempt that fails.
Future<void> showCardDemo(BuildContext context, CardController card) => showGlassSheet<void>(
  context,
  tall: true,
  builder: (ctx) => ListenableBuilder(
    listenable: card,
    builder: (ctx, _) {
      final c = ctx.pn.colors;
      Widget toggle(String label, String line, bool value, ValueChanged<bool> on) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: on),
          ],
        ),
      );
      return ListView(
        padding: EdgeInsets.zero,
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
          const ObLabel('The card is'),
          ChoiceList<CardStatus>(
            items: const [
              (value: CardStatus.inactive, title: 'Inactive', line: 'On its way; Activate is under it', tag: null),
              (value: CardStatus.active, title: 'Active', line: null, tag: null),
              (value: CardStatus.blocked, title: 'Blocked (temporary)', line: null, tag: null),
              (value: CardStatus.blockedForGood, title: 'Blocked for good', line: null, tag: null),
              (value: CardStatus.cancelled, title: 'Cancelled by the bank', line: null, tag: null),
              (value: CardStatus.suspended, title: 'Suspended by the bank', line: null, tag: null),
            ],
            current: card.status,
            onPick: card.setStatus,
          ),
          const ObLabel('Make the next attempt fail'),
          Text(
            'Turn one on, close this, then do what it says: you’ll see that error once, and the switch turns '
            'itself off.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
          ),
          SettingsGroup(
            rows: [
              toggle('The QR isn’t for this card', 'Next time you scan in Activate', card.failQr, (v) {
                card.setDemo(qr: v);
              }),
              toggle('Camera isn’t allowed', 'Next time you tap Activate', card.cameraOff, (v) {
                card.setDemo(camera: v);
              }),
              toggle('Balance is under ৳575', 'Next time you ask for a new card', card.lowBalance, (v) {
                card.setDemo(balance: v);
              }),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Also in the demo: the mPIN 000000 is always wrong; the texted code 000000 is wrong and 111111 has '
            'expired (three wrong codes in a row is too many); the typed code AAAA AAAA doesn’t match.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ],
      );
    },
  ),
);
