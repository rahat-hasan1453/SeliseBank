import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import 'flow_ui.dart' show popIfCurrent;
import 'transfer_keypad.dart';

/// Confirms a payment: Face ID first when available, otherwise (or after
/// cancelling it) the 4-digit PIN. Returns true when confirmed. [verb] is what
/// the money does: "to send ৳500" (the default), "to pay ৳500" for a bill.
/// Mock: any 4 digits are accepted.
Future<bool?> showPinSheet(BuildContext context, {required int amount, String verb = 'send'}) => showGlassSheet<bool>(
  context,
  builder: (_) => _PinSheet(amount: amount, verb: verb),
);

class _PinSheet extends StatefulWidget {
  const _PinSheet({required this.amount, required this.verb});
  final int amount;
  final String verb;

  @override
  State<_PinSheet> createState() => _PinSheetState();
}

class _PinSheetState extends State<_PinSheet> {
  final _auth = LocalAuthentication();
  String _pin = '';
  bool _biometrics = false;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    try {
      final can = await _auth.canCheckBiometrics && (await _auth.getAvailableBiometrics()).isNotEmpty;
      if (!mounted) return;
      setState(() => _biometrics = can);
      if (can) await _faceId();
    } catch (_) {
      // No biometrics here (simulator without enrolment, tests): PIN only.
    }
  }

  Future<void> _faceId() async {
    try {
      final ok = await _auth.authenticate(
        localizedReason:
            '${widget.verb[0].toUpperCase()}${widget.verb.substring(1)} ${pnTaka(widget.amount, decimals: false).replaceFirst(' ', '')}',
        biometricOnly: true,
      );
      if (ok && mounted) Navigator.of(context).pop(true);
    } catch (_) {
      // Cancelled or failed: stay on the PIN.
    }
  }

  void _key(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_pin.length < 4) {
        _pin += k;
      }
    });
    if (_pin.length == 4) {
      // Once, and only while this sheet is on top (extra keys or a dismiss
      // during the pause must not close the screen behind it).
      Future<void>.delayed(const Duration(milliseconds: 150), () {
        if (mounted) popIfCurrent(context, true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Enter your PIN', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          'to ${widget.verb} ${pnTaka(widget.amount, decimals: false).replaceFirst(' ', '')}',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 18),
        Semantics(
          label: '${_pin.length} of 4 digits entered',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 4; i++)
                AnimatedContainer(
                  duration: PNMotion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 9),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _pin.length ? c.textPrimary : Colors.transparent,
                    border: Border.all(color: c.textPrimary, width: 1.5),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        TransferKeypad(onKey: _key, bottomLeft: ''),
        const SizedBox(height: 12),
        PNPressable(
          onTap: _biometrics ? _faceId : null,
          semanticLabel: 'Use Face ID',
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PNIcon(PNGlyph.scanFace, size: 18, color: c.accentWord),
                const SizedBox(width: 6),
                Text('or use Face ID', style: PNTypography.caption1Semi.copyWith(color: c.accentWord)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
