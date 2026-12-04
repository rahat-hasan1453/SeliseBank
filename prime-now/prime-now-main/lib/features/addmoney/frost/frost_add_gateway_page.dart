import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart' show fmtTaka;

/// Add money from another bank, after Proceed: the external secure payment
/// page (white, as the gateway draws it), then the card bank's OTP pages.
/// Figma "From another bank" (500:4841). Pops what paid ("VISA ••1111") once
/// the OTP is submitted, or null if the user leaves.
/// shortcut: a stand-in for the real gateway web view, until the payment API.
class FrostAddGatewayPage extends StatefulWidget {
  const FrostAddGatewayPage({super.key, required this.amount});

  final int amount;

  static Future<String?> open(BuildContext context, {required int amount}) => Navigator.of(
    context,
    rootNavigator: true,
  ).push<String>(MaterialPageRoute(builder: (_) => FrostAddGatewayPage(amount: amount)));

  @override
  State<FrostAddGatewayPage> createState() => _FrostAddGatewayPageState();
}

const _ink = Color(0xFF1B1B1F);
const _soft = Color(0xFF6B6B75);
const _line = Color(0xFFD9D9DE);
const _purple = Color(0xFF5B2EF0);
const _blue = Color(0xFF2B4FD8);

const _wallets = ['bKash', 'Nagad', 'Rocket', 'Upay'];
const _banks = ['BRAC Bank', 'City Bank', 'Dutch-Bangla Bank', 'Eastern Bank', 'Prime Bank'];

class _FrostAddGatewayPageState extends State<FrostAddGatewayPage> {
  /// 0 the payment page, 1 the OTP method, 2 the OTP.
  int _stage = 0;

  /// The payment page's tab: 0 cards, 1 mobile banking, 2 net banking.
  int _tab = 0;
  String? _pick;
  bool _save = false;
  int _method = 0;
  final _card = TextEditingController(), _exp = TextEditingController(), _cvv = TextEditingController();
  final _holder = TextEditingController(), _otp = TextEditingController();

  @override
  void dispose() {
    for (final c in [_card, _exp, _cvv, _holder, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _digits => _card.text.replaceAll(' ', '');
  String get _network => _digits.startsWith('5') ? 'Mastercard' : 'VISA';

  bool get _payOk => _tab == 0
      ? _digits.length == 16 && _exp.text.length == 5 && _cvv.text.length == 3 && _holder.text.trim().length >= 3
      : _pick != null;

  String get _paid => _tab == 0 ? '$_network ••${_digits.substring(12)}' : _pick!;

  void _next(int s) {
    FocusScope.of(context).unfocus();
    setState(() => _stage = s);
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    // Dark status bar icons on the white gateway pages.
    value: SystemUiOverlayStyle.dark,
    child: Theme(
      data: ThemeData.light(),
      child: PopScope(
        canPop: _stage == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _next(_stage - 1);
        },
        child: Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            child: switch (_stage) {
              0 => _payPage(),
              1 => _methodPage(),
              _ => _otpPage(),
            },
          ),
        ),
      ),
    ),
  );

  // ── 1. The secure payment page ────────────────────────────────────────────

  Widget _payPage() => ListView(
    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
    children: [
      Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.chevron_left_rounded, color: _ink, size: 28),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: _ink, size: 22),
          ),
        ],
      ),
      Center(
        child: Container(
          width: 60,
          height: 60,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _line, width: 2),
          ),
          child: Text(
            kBrandBankShort.substring(0, 1),
            style: PNFrost.style(26, FontWeight.w800, color: const Color(0xFF2FB24C)),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Center(
        child: Text(kBrandApp, style: PNFrost.style(15, FontWeight.w600, color: _ink)),
      ),
      const SizedBox(height: 12),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final (icon, label) in const [
            (Icons.headset_mic_outlined, 'Support'),
            (Icons.help_outline_rounded, 'FAQ'),
            (Icons.card_giftcard_rounded, 'Offers'),
            (Icons.login_rounded, 'Login'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFEFEFF3)),
                    child: Icon(icon, size: 16, color: _soft),
                  ),
                  const SizedBox(height: 3),
                  Text(label, style: PNFrost.style(10.5, FontWeight.w500, color: _purple)),
                ],
              ),
            ),
        ],
      ),
      const SizedBox(height: 14),
      Container(
        color: const Color(0xFF2B2B30),
        child: Row(
          children: [
            for (final (i, t) in const ['CARDS', 'MOBILE BANKING', 'NET BANKING'].indexed)
              Expanded(
                child: InkWell(
                  onTap: () => setState(() {
                    _tab = i;
                    _pick = null;
                  }),
                  child: Container(
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: i == _tab ? Colors.white : Colors.transparent, width: 2),
                      ),
                    ),
                    child: Text(t, style: PNFrost.style(10.5, FontWeight.w600, color: Colors.white)),
                  ),
                ),
              ),
          ],
        ),
      ),
      Container(
        color: const Color(0xFFF6F6F8),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: switch (_tab) {
          0 => _cardForm(),
          1 => _list(_wallets),
          _ => _list(_banks),
        },
      ),
      const SizedBox(height: 18),
      _Submit(label: 'Pay ৳${fmtTaka(widget.amount)}', big: true, onTap: _payOk ? () => _next(1) : null),
      const SizedBox(height: 14),
      Text(
        'By clicking the ‘Pay Now’ button you agree to the payment gateway’s Terms of Service.',
        textAlign: TextAlign.center,
        style: PNFrost.style(11, FontWeight.w400, color: _soft),
      ),
    ],
  );

  Widget _cardForm() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text('VISA', style: PNFrost.style(12, FontWeight.w900, color: _blue)),
          const SizedBox(width: 8),
          const _McDots(),
          const SizedBox(width: 8),
          Text('AMEX', style: PNFrost.style(10, FontWeight.w800, color: const Color(0xFF1F72CD))),
          const SizedBox(width: 8),
          Text('Other Cards', style: PNFrost.style(11.5, FontWeight.w500, color: _ink)),
        ],
      ),
      const SizedBox(height: 10),
      _Input(hint: 'Enter Card Number', controller: _card, formatters: [_CardFormat()], max: 19, onChanged: _refresh),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _Input(hint: 'MM/YY', controller: _exp, formatters: [_ExpiryFormat()], max: 5, onChanged: _refresh),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Input(hint: 'CVC/CVV', controller: _cvv, max: 3, obscure: true, onChanged: _refresh),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _Input(hint: 'Card Holder Name', controller: _holder, digits: false, onChanged: _refresh),
      const SizedBox(height: 10),
      InkWell(
        onTap: () => setState(() => _save = !_save),
        child: Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            border: Border.all(color: _line),
            color: Colors.white,
          ),
          child: Row(
            children: [
              Icon(_save ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded, size: 15, color: _soft),
              const SizedBox(width: 4),
              Text('Save card & remember me', style: PNFrost.style(11, FontWeight.w400, color: _soft)),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _list(List<String> names) => Column(
    children: [
      for (final n in names)
        InkWell(
          onTap: () => setState(() => _pick = n),
          child: Container(
            height: 44,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: n == _pick ? _purple : _line, width: n == _pick ? 1.5 : 1),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(n, style: PNFrost.style(13, FontWeight.w500, color: _ink)),
                ),
                Icon(
                  n == _pick ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: 18,
                  color: n == _pick ? _purple : _soft,
                ),
              ],
            ),
          ),
        ),
    ],
  );

  void _refresh(String _) => setState(() {});

  // ── 2. The card bank: how to send the OTP ─────────────────────────────────

  Widget _bankHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
    child: Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: IconButton(
            tooltip: 'Cancel payment',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: _ink, size: 20),
          ),
        ),
        Row(
          children: [
            const Icon(Icons.account_balance_rounded, size: 16, color: _blue),
            const SizedBox(width: 4),
            Text(_tab == 0 ? 'Card issuer' : _pick!, style: PNFrost.style(12, FontWeight.w800, color: _blue)),
            const Spacer(),
            if (_tab == 0)
              _network == 'VISA'
                  ? Text(
                      'VISA',
                      style: PNFrost.style(24, FontWeight.w900, color: _blue).copyWith(fontStyle: FontStyle.italic),
                    )
                  : const _McDots(size: 22),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1, thickness: 1, color: _line),
      ],
    ),
  );

  Widget _methodPage() => ListView(
    children: [
      _bankHeader(),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Transaction authentication by using OTP',
              style: PNFrost.style(21, FontWeight.w700, color: _ink, height: 1.15),
            ),
            const SizedBox(height: 12),
            Text(
              'We’re almost done. To receive One-Time Password for transaction authentication please select a method from:',
              style: PNFrost.style(12.5, FontWeight.w400, color: _ink),
            ),
            const SizedBox(height: 16),
            for (final (i, m) in const ['E-Mail', 'SMS', 'Email & SMS'].indexed)
              InkWell(
                onTap: () => setState(() => _method = i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
                  child: Row(
                    children: [
                      Icon(
                        i == _method ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                        size: 22,
                        color: _blue,
                      ),
                      const SizedBox(width: 8),
                      Text(m, style: PNFrost.style(13, FontWeight.w400, color: _ink)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 60),
            Center(
              child: SizedBox(
                width: 190,
                child: _Submit(label: 'SUBMIT', onTap: () => _next(2)),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  // ── 3. The OTP ────────────────────────────────────────────────────────────

  Widget _otpPage() {
    final d = DateTime.now();
    return ListView(
      children: [
        _bankHeader(),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Transaction authentication by using OTP', style: PNFrost.style(13, FontWeight.w700, color: _ink)),
              const SizedBox(height: 14),
              Text(
                'One-Time Password has been sent to your registered ${const ['email address', 'mobile number', 'mobile number and email address'][_method]}.',
                style: PNFrost.style(12.5, FontWeight.w400, color: _ink),
              ),
              const SizedBox(height: 40),
              for (final row in [
                'Transaction Amount: Tk. ${fmtTaka(widget.amount)}.00 BDT',
                _tab == 0 ? 'Card Number: ************${_digits.substring(12)}' : 'Paid with: $_pick',
                'Purchase Date: ${d.month}/${d.day}/${d.year}',
              ]) ...[Text(row, style: PNFrost.style(12.5, FontWeight.w400, color: _ink)), const SizedBox(height: 18)],
              const SizedBox(height: 12),
              Center(
                child: SizedBox(
                  width: 205,
                  child: Column(
                    children: [
                      Text('OTP', style: PNFrost.style(13, FontWeight.w500, color: _blue)),
                      const SizedBox(height: 4),
                      _Input(hint: '', controller: _otp, max: 6, center: true, autofocus: true, onChanged: _refresh),
                      const SizedBox(height: 4),
                      _Submit(
                        label: 'SUBMIT',
                        onTap: _otp.text.length == 6 ? () => Navigator.of(context).pop(_paid) : null,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 36),
              Center(
                child: TextButton(
                  onPressed: () {
                    _otp.clear();
                    setState(() {});
                    ScaffoldMessenger.of(context)
                        .showSnackBar(const SnackBar(content: Text('A new code has been sent.')));
                  },
                  child: Text(
                    'CLICK HERE TO RECEIVE ANOTHER CODE',
                    style: PNFrost.style(11, FontWeight.w700, color: _blue),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Input extends StatelessWidget {
  const _Input({
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.digits = true,
    this.max,
    this.formatters = const [],
    this.obscure = false,
    this.center = false,
    this.autofocus = false,
  });

  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool digits, obscure, center, autofocus;
  final int? max;
  final List<TextInputFormatter> formatters;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: TextField(
      controller: controller,
      onChanged: onChanged,
      autofocus: autofocus,
      obscureText: obscure,
      textAlign: center ? TextAlign.center : TextAlign.start,
      keyboardType: digits ? TextInputType.number : TextInputType.name,
      textCapitalization: digits ? TextCapitalization.none : TextCapitalization.words,
      inputFormatters: [
        if (digits && formatters.isEmpty) FilteringTextInputFormatter.digitsOnly,
        ...formatters,
        if (max != null) LengthLimitingTextInputFormatter(max),
      ],
      style: PNFrost.style(13, FontWeight.w400, color: _ink),
      cursorColor: _ink,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: PNFrost.style(12.5, FontWeight.w400, color: const Color(0xFF9A9AA3)),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: _line),
        ),
        focusedBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.zero,
          borderSide: BorderSide(color: _blue),
        ),
      ),
    ),
  );
}

class _Submit extends StatelessWidget {
  const _Submit({required this.label, required this.onTap, this.big = false});

  final String label;
  final VoidCallback? onTap;
  final bool big;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? .45 : 1,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(big ? 10 : 2),
        child: Ink(
          height: big ? 56 : 30,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(big ? 10 : 2),
            gradient: const LinearGradient(colors: [Color(0xFF6A2CF5), Color(0xFF4F3BF2)]),
          ),
          child: Center(
            child: Text(label, style: PNFrost.style(big ? 16 : 10, FontWeight.w700, color: Colors.white)),
          ),
        ),
      ),
    ),
  );
}

class _McDots extends StatelessWidget {
  const _McDots({this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.6,
    height: size,
    child: Stack(
      children: [
        Positioned(left: 0, child: _dot(const Color(0xFFEB001B))),
        Positioned(left: size * .6, child: _dot(const Color(0xF2F79E1B))),
      ],
    ),
  );

  Widget _dot(Color c) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: c),
  );
}

/// "4111 1111 1111 1111".
class _CardFormat extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue _, TextEditingValue v) {
    final d = v.text.replaceAll(RegExp(r'\D'), '');
    final t = [for (var i = 0; i < d.length && i < 16; i += 4) d.substring(i, (i + 4).clamp(0, d.length.clamp(0, 16)))]
        .join(' ');
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}

/// "12/29".
class _ExpiryFormat extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue _, TextEditingValue v) {
    final d = v.text.replaceAll(RegExp(r'\D'), '');
    final t = d.length > 2 ? '${d.substring(0, 2)}/${d.substring(2, d.length.clamp(0, 4))}' : d;
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}
