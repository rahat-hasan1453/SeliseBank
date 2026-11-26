import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/flow_ui.dart' show popIfCurrent;

/// Demo: a code that's wrong, and one that has expired. Any other six digits
/// are accepted.
const wrongOtp = '000000';
const expiredOtp = '111111';

/// Wrong codes allowed before the sheet gives up (the bank's rule; 3 for now).
const otpAttempts = 3;

/// The one-time code after the PIN: six boxes over a hidden field that iOS
/// fills from the SMS (one-time-code autofill), and a resend timer. Returns
/// true once the code is right, false after too many wrong codes (the "Too
/// many wrong codes" alert has been shown by then), and null when the
/// customer closes it. A wrong or expired code says so under the boxes and
/// the sheet stays open.
///
/// The email variant (My Profile): [line] in place of "Sent by SMS to …",
/// [change] a link under it that closes the sheet (null) and calls
/// [onChange] (to change where the code went), and [footnote] under Resend.
/// [resendAfter]: how long before Resend (a loan's code: 2:00).
Future<bool?> showOtpSheet(
  BuildContext context, {
  String to = '+880 17•• ••• 345',
  String? line,
  String? change,
  VoidCallback? onChange,
  String? footnote,
  Duration resendAfter = const Duration(seconds: 30),
}) async {
  final ok = await showGlassSheet<bool>(
    context,
    builder: (_) => OtpSheet(
      to: to,
      line: line,
      change: change,
      onChange: onChange,
      footnote: footnote,
      resendAfter: resendAfter,
    ),
  );
  if (ok == false && context.mounted) {
    final support = await showPNAlert(
      context,
      icon: PNGlyph.alertCircle,
      iconColor: context.pn.colors.danger,
      title: 'Too many wrong codes',
      message: 'For your safety, we’ve paused this for now. Try again in a few minutes, or contact support.',
      confirmLabel: 'OK',
      cancelLabel: 'Contact support',
      stacked: true,
    );
    if (support == false && context.mounted) showPNToast(context, 'Opens Contact support');
  }
  return ok;
}

class OtpSheet extends StatefulWidget {
  const OtpSheet({
    super.key,
    required this.to,
    this.resendAfter = const Duration(seconds: 30),
    this.line,
    this.change,
    this.onChange,
    this.footnote,
  });
  final String to;
  final Duration resendAfter;
  final String? line;
  final String? change;
  final VoidCallback? onChange;
  final String? footnote;

  @override
  State<OtpSheet> createState() => _OtpSheetState();
}

class _OtpSheetState extends State<OtpSheet> {
  static const _length = 6;
  final _code = TextEditingController();
  final _focus = FocusNode();
  late int _left = widget.resendAfter.inSeconds;
  Timer? _timer;
  bool _done = false;

  /// What went wrong with the last code; the boxes show it in danger.
  String? _error;
  int _shakes = 0;
  int _misses = 0;

  @override
  void initState() {
    super.initState();
    _code.addListener(_changed);
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _start() {
    _timer?.cancel();
    setState(() => _left = widget.resendAfter.inSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  void _changed() {
    // Typing again clears the last error.
    if (_error != null && _code.text.isNotEmpty && _code.text.length < _length) _error = null;
    setState(() {});
    // The controller also notifies on selection changes: check only once.
    if (_code.text.length == _length && !_done) {
      _done = true;
      Future<void>.delayed(const Duration(milliseconds: 250), _check);
    }
  }

  /// Mock: [wrongOtp] is wrong, [expiredOtp] has expired, anything else is right.
  void _check() {
    // Resend during the pause cleared the boxes: nothing to check.
    if (!mounted || _code.text.length != _length) return;
    final code = _code.text;
    if (code != wrongOtp && code != expiredOtp) {
      HapticFeedback.mediumImpact();
      popIfCurrent(context, true);
      return;
    }
    HapticFeedback.heavyImpact();
    if (code == expiredOtp) {
      // Doesn't count as an attempt; Resend is ready straight away.
      _timer?.cancel();
      _left = 0;
      _error = 'That code has expired. Tap Resend code for a new one.';
    } else {
      _misses++;
      if (_misses >= otpAttempts) {
        popIfCurrent(context, false);
        return;
      }
      final left = otpAttempts - _misses;
      _error = 'That code isn’t right. $left ${left == 1 ? 'try' : 'tries'} left.';
    }
    setState(() => _shakes++);
    // The danger borders show the code, then the boxes clear for another go.
    Future<void>.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _code.clear();
      _done = false;
      _focus.requestFocus();
    });
  }

  void _resend() {
    HapticFeedback.selectionClick();
    _code.clear();
    _done = false;
    _error = null;
    _start();
    showPNToast(context, 'New code sent');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final code = _code.text;
    final bad = _error != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Enter the code', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          widget.line ?? 'Sent by SMS to ${widget.to}',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        if (widget.change != null)
          PNPressable(
            onTap: () {
              // A second tap mustn't close the screen behind the sheet.
              if (!(ModalRoute.of(context)?.isCurrent ?? false)) return;
              Navigator.of(context).pop();
              widget.onChange?.call();
            },
            semanticLabel: widget.change,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Text(widget.change!, style: PNTypography.caption1Semi.copyWith(color: c.accentWord)),
            ),
          ),
        const SizedBox(height: 18),
        GestureDetector(
          onTap: _focus.requestFocus,
          child: Stack(
            children: [
              // The real field: invisible, but it takes the keyboard and the SMS autofill.
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    key: const ValueKey('otp-field'),
                    controller: _code,
                    focusNode: _focus,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(_length),
                    ],
                    showCursor: false,
                    enableInteractiveSelection: false,
                  ),
                ),
              ),
              IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_shakes),
                  tween: Tween(begin: _shakes == 0 ? 1 : 0, end: 1),
                  duration: const Duration(milliseconds: 360),
                  builder: (_, t, child) {
                    final x = t >= 1 ? 0.0 : 8 * (1 - t) * (((t * 8).floor().isEven) ? -1 : 1);
                    return Transform.translate(offset: Offset(x, 0), child: child);
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        _Box(
                          digit: i < code.length ? code[i] : null,
                          active: i == code.length,
                          bad: bad && (code.length == _length || code.isEmpty),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (bad) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.danger),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _left > 0
            ? Text(
                'Resend code in ${_left ~/ 60}:${(_left % 60).toString().padLeft(2, '0')}',
                style: PNTypography.caption1.copyWith(color: c.textSecondary),
              )
            : PNPressable(
                onTap: _resend,
                semanticLabel: 'Resend code',
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Text('Resend code', style: PNTypography.caption1Semi.copyWith(color: c.accentWord)),
                ),
              ),
        if (widget.footnote != null) ...[
          const SizedBox(height: 6),
          Text(widget.footnote!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.digit, required this.active, this.bad = false});
  final String? digit;
  final bool active;

  /// The last code was wrong or expired: danger borders.
  final bool bad;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      width: 46,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: c.isDark ? .08 : .6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: bad
              ? c.danger
              : active
              ? c.accentWord
              : Colors.white.withValues(alpha: c.isDark ? .18 : .7),
          width: bad || active ? 1.6 : 1,
        ),
      ),
      child: Text(digit ?? '', style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
    );
  }
}
