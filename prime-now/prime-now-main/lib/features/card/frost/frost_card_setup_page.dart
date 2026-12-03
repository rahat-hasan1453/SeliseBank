import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../home/frost_cards_tilted.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_card_data.dart';
import 'frost_card_widgets.dart';

enum _Step { design, delivery, activation }

/// The new card's set-up, opened from Block card's "Set up" / "Edit" (Figma
/// "New Card Visual", "Delivery Details", "Card Activation": steps 1–3).
/// Returns the new card, or null when closed.
class FrostCardSetupPage extends StatefulWidget {
  const FrostCardSetupPage({super.key, required this.card, this.current});

  final FrostPayCard card;

  /// Answers from an earlier set-up (Edit).
  final FrostNewCard? current;

  static Future<FrostNewCard?> open(BuildContext context, {required FrostPayCard card, FrostNewCard? current}) =>
      Navigator.of(context, rootNavigator: true).push<FrostNewCard>(
        MaterialPageRoute(
          builder: (_) => FrostCardSetupPage(card: card, current: current),
        ),
      );

  @override
  State<FrostCardSetupPage> createState() => _FrostCardSetupPageState();
}

class _FrostCardSetupPageState extends State<FrostCardSetupPage> {
  /// Names for [frostCardLooks], in order.
  static const _designs = ['Aurora', 'Ruby', 'Gold'];

  _Step _step = _Step.design;
  late int _design = widget.current?.design ?? widget.card.look;
  late final _name = TextEditingController(text: widget.current?.nameOnCard ?? widget.card.holder);

  // Delivery: where the customer lives now, or another address (Figma's fields).
  late bool _home = widget.current == null || widget.current!.address == frostHomeAddress;
  final _division = TextEditingController(text: 'Dhaka');
  final _district = TextEditingController(text: 'Dhaka');
  final _thana = TextEditingController(text: 'Dhanmondi');
  final _post = TextEditingController(text: '1207');
  final _road = TextEditingController(text: 'Road 03, Block E, Dhanmondi');
  final _house = TextEditingController(text: 'House 20/3');
  late final _email = TextEditingController(text: widget.current?.email ?? '');

  late bool? _onlineNow = widget.current?.onlineNow;

  @override
  void dispose() {
    for (final c in [_name, _division, _district, _thana, _post, _road, _house, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  // Name on card: Figma's rules, 8 to 20 characters, letters and spaces only.
  String get _nameText => _name.text.trim();
  bool get _longEnough => _nameText.length >= 8 && _nameText.length <= 20;
  bool get _plain => _nameText.isNotEmpty && RegExp(r'^[A-Za-z ]+$').hasMatch(_nameText);
  bool get _nameOk => _longEnough && _plain;

  bool get _addressOk =>
      _home || [_division, _district, _thana, _post, _road, _house].every((c) => c.text.trim().isNotEmpty);

  String get _address => _home
      ? frostHomeAddress
      : '${_house.text.trim()}, ${_road.text.trim()}, ${_thana.text.trim()}, ${_district.text.trim()} ${_post.text.trim()}';

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() => switch (_step) {
    _Step.design => Navigator.of(context).pop(),
    _Step.delivery => _go(_Step.design),
    _Step.activation => _go(_Step.delivery),
  };

  void _save() => Navigator.of(context).pop(
    FrostNewCard(
      design: _design,
      nameOnCard: _nameText.toUpperCase(),
      address: _address,
      email: _email.text.trim(),
      onlineNow: _onlineNow!,
    ),
  );

  static String _label(_Step s) => switch (s) {
    _Step.design => 'Design',
    _Step.delivery => 'Delivery',
    _Step.activation => 'Activation',
  };

  @override
  Widget build(BuildContext context) {
    final i = _Step.values.indexOf(_step);
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: 'New card',
        closes: i == 0,
        onLeading: _back,
        trail: [
          for (final s in _Step.values.take(i))
            FrostTrailChip(
              label: s == _Step.design ? _designs[_design] : (_home ? 'Home' : 'Other address'),
              onTap: () => _go(s),
            ),
          FrostTrailChip.now(label: '${i + 1} of 3 · ${_label(_step)}'),
          for (final s in _Step.values.skip(i + 1)) FrostTrailChip.next(label: _label(s)),
        ],
        cta: switch (_step) {
          _Step.design => FrostCta(label: 'Add delivery details', enabled: _nameOk, onTap: () => _go(_Step.delivery)),
          _Step.delivery => FrostCta(
            label: 'Choose activation',
            enabled: _addressOk,
            onTap: () => _go(_Step.activation),
          ),
          _Step.activation => FrostCta(label: 'Save & continue', enabled: _onlineNow != null, onTap: _save),
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 240),
          child: switch (_step) {
            _Step.design => _designStep(),
            _Step.delivery => _deliveryStep(),
            _Step.activation => _activationStep(),
          },
        ),
      ),
    );
  }

  Widget _designStep() {
    final width = MediaQuery.sizeOf(context).width - 72;
    return ListView(
      key: const ValueKey('design'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Choose your card design'),
        const SizedBox(height: 18),
        Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: FrostCardFace(
              key: ValueKey(_design),
              card: widget.card,
              width: width,
              look: _design,
              name: _nameText.isEmpty ? 'NAME ON CARD' : _nameText.toUpperCase(),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var d = 0; d < _designs.length; d++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: PNPressable(
                  onTap: () => setState(() => _design = d),
                  semanticLabel: _designs[d],
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 40,
                        height: 40,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: d == _design ? PNFrost.text : const Color(0x33FFFFFF), width: 2),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [frostCardLooks[d].$1, frostCardLooks[d].$2],
                            ),
                          ),
                          child: d == _design ? const Icon(Icons.check_rounded, size: 18, color: PNFrost.text) : null,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _designs[d],
                        style: PNFrost.style(
                          12,
                          FontWeight.w600,
                          color: d == _design ? PNFrost.text : PNFrost.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
        FrostField(label: 'Name on card', controller: _name, maxLength: 20, onChanged: (_) => setState(() {})),
        const SizedBox(height: 10),
        _Rule(ok: _longEnough, text: '8 to 20 characters'),
        const SizedBox(height: 6),
        _Rule(ok: _plain, text: 'Letters and spaces only, no symbols like @ or #'),
      ],
    );
  }

  Widget _deliveryStep() => ListView(
    key: const ValueKey('delivery'),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      const FrostH1('Where should we send it?', sub: 'Your new card is delivered in 2–3 working days.'),
      const SizedBox(height: 16),
      _Choice(
        title: 'Where I live now',
        line: frostHomeAddress,
        icon: HugeIcons.strokeRoundedHome01,
        selected: _home,
        onTap: () => setState(() => _home = true),
      ),
      const SizedBox(height: 10),
      _Choice(
        title: 'Another address',
        line: 'An office or somewhere else',
        icon: HugeIcons.strokeRoundedLocation01,
        selected: !_home,
        onTap: () => setState(() => _home = false),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _home
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const FrostLabel('Delivery address'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _field('Division', _division)),
                        const SizedBox(width: 8),
                        Expanded(child: _field('District / City', _district)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: _field('Upazila / Thana', _thana)),
                        const SizedBox(width: 8),
                        Expanded(child: _field('Post office', _post, digits: true)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _field('Village / Road', _road),
                    const SizedBox(height: 8),
                    _field('House / Holding number', _house),
                  ],
                ),
              ),
      ),
      const SizedBox(height: 22),
      const FrostLabel('Email (optional)'),
      const SizedBox(height: 10),
      FrostField(label: 'Email', controller: _email, hint: 'For delivery updates'),
    ],
  );

  Widget _field(String label, TextEditingController c, {bool digits = false}) =>
      FrostField(label: label, controller: c, digits: digits, onChanged: (_) => setState(() {}));

  Widget _activationStep() => ListView(
    key: const ValueKey('activation'),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      const FrostH1(
        'When do you want to start using it?',
        sub: 'The physical card arrives in 2–3 working days either way.',
      ),
      const SizedBox(height: 16),
      _Choice(
        title: 'Online payments right away',
        line: 'Get a pre-activated virtual card for online payments now. The physical card for shops and ATMs follows.',
        icon: HugeIcons.strokeRoundedFlash,
        selected: _onlineNow == true,
        onTap: () => setState(() => _onlineNow = true),
      ),
      const SizedBox(height: 10),
      _Choice(
        title: 'Everything after it arrives',
        line: 'All payments switch on once the physical card is delivered and verified.',
        icon: HugeIcons.strokeRoundedTruckDelivery,
        selected: _onlineNow == false,
        onTap: () => setState(() => _onlineNow = false),
      ),
    ],
  );
}

/// A single-choice row with an icon tile and the round mark.
class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.line,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String line;
  final List<List<dynamic>> icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: title,
    child: FrostCard(
      tint: selected ? const Color(0xFF9DB8FF) : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
            child: Center(
              child: HugeIcon(icon: icon, size: 20, color: PNFrost.text),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNFrost.style(15, FontWeight.w600)),
                const SizedBox(height: 3),
                Text(line, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FrostRadio(on: selected),
        ],
      ),
    ),
  );
}

/// One name rule, ticked green once it's met.
class _Rule extends StatelessWidget {
  const _Rule({required this.ok, required this.text});

  final bool ok;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
        size: 15,
        color: ok ? const Color(0xFF7BE89A) : PNFrost.textMuted,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: PNFrost.style(12.5, FontWeight.w400, color: ok ? PNFrost.textSoft : PNFrost.textMuted),
        ),
      ),
    ],
  );
}
