import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import 'circle_data.dart';
import 'circle_sheets.dart';
import 'circle_ui.dart';
import 'new_request.dart';
import '../../brand/brand_config.dart';

/// What the Home widget asks Split NOW to open on top of its landing page.
abstract final class CircleAction {
  static const newRequest = 'New Request';
  static const connect = 'Connect';

  /// "Person:abir": their profile.
  static const person = 'Person:';
}

/// Opens Split NOW (Home's Split NOW widget and icon). Only once the account is
/// open: reached without one ([hasAccount] false), it closes back. [action]
/// goes straight on to New Request, Connect or a person's profile.
Future<void> openMyCircle(
  BuildContext context, {
  CircleBook? book,
  bool hasAccount = true,
  ({String name, String last4})? owner,
  String? action,
}) {
  final b = book ?? circleBook;
  if (owner != null) b.owner = owner;
  // Rises from the bottom, as every app opened from Home does; pages inside
  // Split NOW (a profile) slide in from the side.
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: circleRoute),
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: ObPage(child: MyCirclePage(book: b, hasAccount: hasAccount, action: action)),
      ),
    ),
  );
}

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => ObPage(child: page)));

void openProfile(BuildContext context, CircleBook book, String id) =>
    _push(context, ProfilePage(book: book, id: id));

/// Split NOW: the totals, your people as a solar system, My Activity, and
/// Connect / New Request. Nobody connected yet: New to Split NOW.
class MyCirclePage extends StatefulWidget {
  const MyCirclePage({super.key, required this.book, this.hasAccount = true, this.action});
  final CircleBook book;
  final bool hasAccount;
  final String? action;

  @override
  State<MyCirclePage> createState() => _MyCirclePageState();
}

class _MyCirclePageState extends State<MyCirclePage> {
  CircleBook get _book => widget.book;

  /// My Activity: Pending only.
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Stage guard: Split NOW needs an open account.
      if (!widget.hasAccount) {
        Navigator.of(context).maybePop();
        return;
      }
      final a = widget.action;
      if (a == CircleAction.newRequest && !_book.isEmpty) _newRequest();
      if (a == CircleAction.connect) _connect();
      if (a != null && a.startsWith(CircleAction.person)) {
        final id = a.substring(CircleAction.person.length);
        if (_book.allPeople[id]?.gone == false) openProfile(context, _book, id);
      }
    });
  }

  void _newRequest([CircleKind? kind]) => openNewRequest(context, _book, kind: kind);
  void _connect() => connectWithToast(context, _book);
  void _demo() => showCircleDemo(context, _book);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _book,
    builder: (context, _) => Column(
      children: [
        FlowHeader(
          title: 'Split',
          accent: ' NOW',
          onClose: null,
          onBack: () => Navigator.of(context).maybePop(),
          onTitleHold: _demo,
        ),
        Expanded(child: _book.isEmpty ? _welcome() : _landing()),
      ],
    ),
  );

  // ── New to Split NOW ──

  Widget _welcome() {
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: PNSpace.edge),
            // The art takes about a third of the room (never more than 230pt);
            // the rest sits centred around it, so it never towers over the words.
            child: LayoutBuilder(
              builder: (context, box) => Column(
                children: [
                  const Spacer(),
                  SizedBox(height: (box.maxHeight * .34).clamp(120.0, 230.0), child: _SampleSolar(me: _initial)),
                  const SizedBox(height: 20),
                  const ObBigTitleLine('Money with your people, ', 'sorted'),
                  // The three ways below say what it does; no paragraph repeating them.
                  const SizedBox(height: 18),
                  for (final (k, t, d) in const [
                    (CircleKind.spend, 'Split a shared bill', 'Everyone gets their share as a request'),
                    (CircleKind.borrow, 'Borrow till payday', 'Pay it back whenever you’re ready'),
                    (CircleKind.contrib, 'Ask for a contribution', 'Eid salami or a gift pool, nothing to pay back'),
                  ])
                    _WelcomeRow(glyph: k.glyph, title: t, line: d),
                  const SizedBox(height: 4),
                  const ServiceInfo('You both see the same requests. Everyone you connect with banks with $kBrandApp.'),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PNButton(
                label: 'Connect your first person',
                icon: PNGlyph.scan,
                size: PNButtonSize.lg,
                expand: true,
                onPressed: _connect,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String get _initial => _book.owner.name.isEmpty ? 'M' : _book.owner.name[0].toUpperCase();

  // ── The landing ──

  Widget _landing() {
    final c = context.pn.colors;
    final cards = _book.activity(pending: _pending);
    final ins = _book.comingIn, outs = _book.goingOut;
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const PageStorageKey('circle-landing'),
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 24),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Tile(
                      incoming: true,
                      amount: sumOf(ins),
                      line: ins.isEmpty
                          ? 'Nothing yet'
                          : 'from ${_people(CircleBook.peopleIn(ins))}',
                      onTap: () => _push(context, FlowsPage(book: _book, incoming: true)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Tile(
                      incoming: false,
                      amount: sumOf(outs),
                      line: outs.isEmpty ? 'Nothing yet' : 'to ${_people(CircleBook.peopleIn(outs))}',
                      onTap: () => _push(context, FlowsPage(book: _book, incoming: false)),
                    ),
                  ),
                ],
              ),
              SizedBox(
                height: 300,
                child: CircleSolar(
                  book: _book,
                  me: _initial,
                  onPerson: (p) => openProfile(context, _book, p.id),
                  onAll: () => _push(context, EveryonePage(book: _book)),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text('My Activity', style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 18)),
                  ),
                  FlowChip(
                    label: 'All',
                    height: 34,
                    primary: !_pending,
                    onTap: () => setState(() => _pending = false),
                  ),
                  const SizedBox(width: 6),
                  FlowChip(
                    label: 'Pending',
                    height: 34,
                    primary: _pending,
                    onTap: () => setState(() => _pending = true),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_book.parts.isEmpty)
                _FirstRequest(name: _book.people.first.firstName, onKind: _newRequest)
              else if (cards.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Nothing pending.',
                    textAlign: TextAlign.center,
                    style: PNTypography.body.copyWith(color: c.textSecondary),
                  ),
                )
              else
                for (final rs in cards)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ActivityCard(book: _book, parts: rs, onTap: () => openCard(context, _book, rs)),
                  ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: PNButton.secondary(
                  label: 'Connect',
                  icon: PNGlyph.scan,
                  size: PNButtonSize.lg,
                  expand: true,
                  onPressed: _connect,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: PNButton(
                  label: 'New Request',
                  icon: PNGlyph.plus,
                  size: PNButtonSize.lg,
                  expand: true,
                  onPressed: _newRequest,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

String _people(int n) => '$n ${n == 1 ? 'person' : 'people'}';

/// A big two-part line, the second part green ("…, sorted").
class ObBigTitleLine extends StatelessWidget {
  const ObBigTitleLine(this.first, this.accent, {super.key});
  final String first;
  final String accent;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: first),
          TextSpan(
            text: accent,
            style: TextStyle(color: c.accentWord),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 27, height: 1.15),
    );
  }
}

/// An info glyph and a line, not boxed.
class ServiceInfo extends StatelessWidget {
  const ServiceInfo(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => InfoLines([(PNGlyph.info, text)]);
}

/// A way to use Split NOW: its glyph and two lines (not boxed: not tappable).
class _WelcomeRow extends StatelessWidget {
  const _WelcomeRow({required this.glyph, required this.title, required this.line});
  final PNGlyph glyph;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          PNGlassIcon(size: 38, child: PNGlyphMark(svgBody: glyph.body, size: 18)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// New to Split NOW's sample: you and four sample people, floating gently.
class _SampleSolar extends StatefulWidget {
  const _SampleSolar({required this.me});
  final String me;

  @override
  State<_SampleSolar> createState() => _SampleSolarState();
}

class _SampleSolarState extends State<_SampleSolar> with SingleTickerProviderStateMixin {
  late final _float = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  static final _sample = [
    (CirclePerson(id: 'nr', name: 'Nayana Rahman', last4: '', color: circleColors[2]), '+৳1,500', true, .22, .22),
    (CirclePerson(id: 'th', name: 'Tanvir Hassan', last4: '', color: circleColors[1]), '−৳800', false, .8, .26),
    (CirclePerson(id: 'sa', name: 'Sumaiya Akter', last4: '', color: circleColors[3]), '+৳2,000', true, .86, .72),
    (CirclePerson(id: 'ab', name: 'Abir Bhuiyan', last4: '', color: circleColors[0]), '+৳600', true, .16, .76),
  ];

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final avatar = (h * .2).clamp(30.0, 44.0);
          return AnimatedBuilder(
            animation: _float,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SampleRings(
                      c.isDark ? Colors.white.withValues(alpha: .18) : c.textPrimary.withValues(alpha: .14),
                    ),
                  ),
                ),
                Center(child: MeFace(widget.me, size: (h * .3).clamp(44.0, 72.0))),
                for (final (k, (p, chip, incoming, x, y)) in _sample.indexed)
                  Positioned(
                    left: w * x - 30,
                    top: h * y - avatar / 2 + 4 * math.sin(_float.value * 2 * math.pi + k * .6 * math.pi),
                    width: 60,
                    child: Column(
                      children: [
                        CircleFace(p, size: avatar),
                        Transform.translate(
                          offset: const Offset(0, -5),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(99),
                              color: (incoming ? c.kvPositive : c.kvExpense).withValues(alpha: .9),
                            ),
                            child: Text(
                              chip,
                              style: PNTypography.caption3Semi.copyWith(
                                color: PNPalette.ink,
                                fontSize: 10,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SampleRings extends CustomPainter {
  _SampleRings(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = color;
    final centre = size.center(Offset.zero);
    canvas.drawOval(Rect.fromCenter(center: centre, width: size.width * .76, height: size.height * .7), p);
    canvas.drawOval(Rect.fromCenter(center: centre, width: size.width * .44, height: size.height * .42), p);
  }

  @override
  bool shouldRepaint(_SampleRings old) => old.color != color;
}

/// "Make your first request": dashed, with the three kinds as buttons.
class _FirstRequest extends StatelessWidget {
  const _FirstRequest({required this.name, required this.onKind});
  final String name;
  final ValueChanged<CircleKind> onKind;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return CustomPaint(
      painter: _DashedBox(c.textPrimary.withValues(alpha: .35)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Make your first request',
              textAlign: TextAlign.center,
              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text(
              'You’re connected with $name. What do you want to do?',
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final k in CircleKind.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PNButton.secondary(label: k.title, icon: k.glyph, expand: true, onPressed: () => onKind(k)),
              ),
          ],
        ),
      ),
    );
  }
}

class _DashedBox extends CustomPainter {
  _DashedBox(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox old) => old.color != color;
}

/// Coming In / Going Out on the landing: strongly tinted, an arrow, the
/// amount and "from / to N people".
class _Tile extends StatelessWidget {
  const _Tile({required this.incoming, required this.amount, required this.line, required this.onTap});
  final bool incoming;
  final num amount;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = incoming ? c.kvPositive : c.kvExpense;
    final label = incoming ? 'Coming In' : 'Going Out';
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: '$label, ${circleTaka(amount)}, $line',
      child: CircleGlass(
        tint: t,
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: PNTypography.caption1.copyWith(color: c.textPrimary))),
                _Arrow(incoming: incoming),
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(circleTaka(amount), style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24)),
            ),
            Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}

/// ↓ green (coming in) or ↑ pink (going out) on a tinted disc.
class _Arrow extends StatelessWidget {
  const _Arrow({required this.incoming, this.size = 26});
  final bool incoming;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = incoming ? c.kvPositive : c.kvExpense;
    return Container(
      width: size,
      height: size,
      // Solid, with a dark arrow: it reads on its own tinted card.
      decoration: BoxDecoration(shape: BoxShape.circle, color: t),
      child: Center(
        child: Transform.rotate(
          angle: incoming ? math.pi : 0,
          child: PNIcon(PNGlyph.arrowUp, size: size * .55, color: c.isDark ? PNPalette.ink : Colors.white, stroke: 2.4),
        ),
      ),
    );
  }
}

// ── Coming In / Going Out ──

/// Expected Incoming / Outgoing: the summary, then one card per person.
class FlowsPage extends StatelessWidget {
  const FlowsPage({super.key, required this.book, required this.incoming});
  final CircleBook book;
  final bool incoming;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final c = context.pn.colors;
      final t = incoming ? c.kvPositive : c.kvExpense;
      final rs = incoming ? book.comingIn : book.goingOut;
      final byPerson = <String, List<CirclePart>>{};
      for (final r in rs) {
        (byPerson[r.other] ??= []).add(r);
      }
      Widget stat(int n, String what) => Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$n',
              style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w700),
            ),
            TextSpan(text: ' $what'),
          ],
        ),
        style: PNTypography.caption1.copyWith(color: c.textSecondary),
      );
      return Column(
        children: [
          FlowHeader(
            title: incoming ? 'Coming' : 'Going',
            accent: incoming ? ' In' : ' Out',
            onClose: null,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
              children: [
                CircleGlass(
                  tint: t,
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              incoming ? 'Expected Incoming' : 'Expected Outgoing',
                              style: PNTypography.caption1.copyWith(color: c.textPrimary),
                            ),
                          ),
                          _Arrow(incoming: incoming),
                        ],
                      ),
                      Text(
                        circleTaka(sumOf(rs)),
                        style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 32),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .15)),
                      ),
                      Wrap(
                        spacing: 14,
                        runSpacing: 4,
                        children: [
                          stat(byPerson.length, byPerson.length == 1 ? 'person' : 'people'),
                          stat(rs.length, rs.length == 1 ? 'request' : 'requests'),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (rs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      incoming ? 'Nothing coming in right now.' : 'Nothing going out right now.',
                      textAlign: TextAlign.center,
                      style: PNTypography.body.copyWith(color: c.textSecondary),
                    ),
                  ),
                for (final MapEntry(key: id, value: items) in byPerson.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _PersonCard(book: book, id: id, items: items, incoming: incoming),
                  ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({required this.book, required this.id, required this.items, required this.incoming});
  final CircleBook book;
  final String id;
  final List<CirclePart> items;
  final bool incoming;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = book.person(id);
    final back = incoming ? book.goingOutTo(id) : book.comingInFrom(id);
    final payable = book.payable(id);
    final canPay = !incoming && payable.isNotEmpty;
    final divider = Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1));
    return CircleGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: PNPressable(
                    onTap: () => openProfile(context, book, id),
                    scale: .98,
                    semanticLabel: '${p.name}, A/C ${p.last4}. Open profile',
                    child: Row(
                      children: [
                        CircleFace(p, size: 34),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.firstName,
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16),
                            ),
                            Text(
                              'A/C …${p.last4}',
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      circleTaka(sumOf(items)),
                      style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 17),
                    ),
                    if (incoming)
                      Text(
                        'expected in',
                        style: PNTypography.caption2Medium.copyWith(color: c.kvPositive, fontSize: 11.5),
                      )
                    else if (canPay) ...[
                      const SizedBox(height: 4),
                      PNButton(
                        label: 'Pay Now',
                        size: PNButtonSize.sm,
                        onPressed: () => showPaySheet(context, book, book.payPlan(id, payable, PayVerb.pay)),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          for (final r in items) ...[divider, PartLine(part: r, onTap: () => openPart(context, book, r))],
          if (back.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: PNPressable(
                onTap: () => openProfile(context, book, id),
                scale: .98,
                semanticLabel: incoming
                    ? '${p.firstName} is also expecting ${circleTaka(sumOf(back))} from you'
                    : 'You’re also expecting ${circleTaka(sumOf(back))} from ${p.firstName}',
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: (incoming ? c.kvExpense : c.kvPositive).withValues(alpha: .14),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              incoming
                                  ? '${p.firstName} is also expecting ${circleTaka(sumOf(back))} from you'
                                  : 'You’re also expecting ${circleTaka(sumOf(back))} from ${p.firstName}',
                              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13),
                            ),
                            Text(
                              book.canEven(id) ? 'Open profile to even up' : 'Open profile to settle',
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ── Your People ──

/// Everyone you're connected with: search, then each person's net.
class EveryonePage extends StatefulWidget {
  const EveryonePage({super.key, required this.book});
  final CircleBook book;

  @override
  State<EveryonePage> createState() => _EveryonePageState();
}

class _EveryonePageState extends State<EveryonePage> {
  String _query = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.book,
    builder: (context, _) {
      final c = context.pn.colors;
      final book = widget.book;
      final all = book.everyone(_query);
      return Column(
        children: [
          FlowHeader(
            title: 'Your',
            accent: ' People',
            onClose: null,
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                PNNativeGlass(
                  height: 48,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        PNIcon(PNGlyph.search, size: 18, color: c.textSecondary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            onChanged: (v) => setState(() => _query = v),
                            style: PNTypography.body.copyWith(color: c.textPrimary),
                            decoration: InputDecoration.collapsed(
                              hintText: 'Search your people',
                              hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                CircleLabel(_people(all.length)),
                if (all.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Text(
                      'No one by that name.',
                      textAlign: TextAlign.center,
                      style: PNTypography.body.copyWith(color: c.textSecondary),
                    ),
                  )
                else
                  CircleGlass(
                    child: Column(
                      children: [
                        for (final (i, p) in all.indexed) ...[
                          if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                          _EveryoneRow(book: book, person: p),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
            child: PNButton(
              label: 'Connect someone new',
              icon: PNGlyph.scan,
              size: PNButtonSize.lg,
              expand: true,
              onPressed: () => connectWithToast(context, book),
            ),
          ),
        ],
      );
    },
  );
}

class _EveryoneRow extends StatelessWidget {
  const _EveryoneRow({required this.book, required this.person});
  final CircleBook book;
  final CirclePerson person;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final n = book.net(person.id);
    final both = book.bothWays(person.id);
    final what = n == 0 ? 'Nothing open' : '${n > 0 ? 'Coming in' : 'Going out'}${both ? ' · net' : ''}';
    return PNPressable(
      onTap: () => openProfile(context, book, person.id),
      scale: .99,
      semanticLabel: '${person.name}, $what${n == 0 ? '' : ' ${circleTaka(n.abs())}'}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            CircleFace(person, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(
                    '${Brand.app} •• ${person.last4}',
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(what, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
                if (n != 0)
                  Text(
                    circleTaka(n.abs()),
                    style: PNTypography.bodySemi.copyWith(color: n > 0 ? c.kvPositive : c.textPrimary, fontSize: 15),
                  ),
              ],
            ),
            const SizedBox(width: 6),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

// ── Profile Details ──

/// A person: who they are, what's coming in and going out, the money between
/// you, and Pay Your Side / Even Up. ⋯: Disconnect.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.book, required this.id});
  final CircleBook book;
  final String id;

  Future<void> _more(BuildContext context) async {
    final p = book.person(id);
    final f = p.firstName;
    final pick = await showCupertinoModalPopup<String>(
      context: context,
      builder: (ctx) => CupertinoTheme(
        data: const CupertinoThemeData(primaryColor: CupertinoColors.systemBlue),
        child: CupertinoActionSheet(
          actions: [
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop('remove'),
              child: Text('Disconnect from $f'),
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
    if (!context.mounted) return;
    if (pick == 'remove') {
      if (!book.canRemove(id)) {
        await showPNAlert(
          context,
          title: 'Settle up first',
          message: 'You and $f still have open requests. Pay, decline or cancel them, then you can disconnect.',
          cancelLabel: 'OK',
          confirmLabel: null,
        );
        return;
      }
      final ok = await showPNAlert(
        context,
        title: 'Disconnect from $f?',
        message: 'You and $f won’t see each other in Split NOW any more. Your history stays. '
            'You can connect again by QR.',
        cancelLabel: 'Keep',
        confirmLabel: 'Disconnect',
        destructive: true,
      );
      if (ok != true || !context.mounted) return;
      book.remove(id);
      backToCircle(context);
      showPNToast(context, 'Disconnected from $f');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final c = context.pn.colors;
      final p = book.person(id);
      final ins = book.comingInFrom(id), outs = book.goingOutTo(id), payable = book.payable(id);
      final canEven = book.canEven(id);
      return Column(
        children: [
          FlowHeader(
            title: 'Profile',
            accent: ' Details',
            onClose: null,
            onBack: () => Navigator.of(context).maybePop(),
            trailing: GlassCircleButton(icon: PNGlyph.more, label: 'More', size: 44, onTap: () => _more(context)),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 24),
              children: [
                CircleGlass(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
                  child: Column(
                    children: [
                      CircleFace(p, size: 72),
                      const SizedBox(height: 10),
                      Text(p.name, style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 20)),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const PnMark(size: 14),
                          const SizedBox(width: 4),
                          Text(
                            '${Brand.app} •• ${p.last4}',
                            style: PNTypography.caption1.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _TotalBlock(book: book, title: 'Total Coming In', items: ins, color: c.kvPositive),
                const SizedBox(height: 12),
                _TotalBlock(book: book, title: 'Total Going Out', items: outs, color: c.kvExpense),
                const SizedBox(height: 12),
                _MoneyCard(book: book, person: p),
              ],
            ),
          ),
          if (payable.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ObPrimaryButton(
                    label: 'Pay Your Side · ${circleTaka(sumOf(payable))}',
                    onTap: () => showPaySheet(context, book, book.payPlan(id, payable, PayVerb.pay)),
                  ),
                  if (canEven)
                    PNTextButton(
                      label: 'Even Up · Pay ${circleTaka(-book.evenNet(id))}',
                      onTap: () => showPaySheet(context, book, book.evenUpPlan(id)),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

/// "Total Coming In ৳5,000" and its items, or "Nothing".
class _TotalBlock extends StatelessWidget {
  const _TotalBlock({required this.book, required this.title, required this.items, required this.color});
  final CircleBook book;
  final String title;
  final List<CirclePart> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final divider = Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1));
    return CircleGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Dot(color),
                Expanded(
                  child: Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                ),
                Text(circleTaka(sumOf(items)), style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 16)),
              ],
            ),
          ),
          if (items.isEmpty) ...[
            divider,
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Text('Nothing', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ),
          ],
          for (final r in items) ...[divider, PartLine(part: r, onTap: () => openPart(context, book, r))],
        ],
      ),
    );
  }
}

/// "Money with Nayana · Last 6 months · See all ›", the totals and
/// the monthly bars. Opens "Nayana & You".
class _MoneyCard extends StatelessWidget {
  const _MoneyCard({required this.book, required this.person});
  final CircleBook book;
  final CirclePerson person;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final h = book.history(person.id);
    final tin = h.where((x) => x.incoming).fold<num>(0, (a, x) => a + x.amount);
    final tout = h.where((x) => !x.incoming).fold<num>(0, (a, x) => a + x.amount);
    final small = PNTypography.caption1.copyWith(color: c.textSecondary);
    return PNPressable(
      onTap: () => _push(context, HistoryPage(book: book, id: person.id)),
      scale: .98,
      semanticLabel: 'Money with ${person.firstName}, came in ${circleTaka(tin)}, '
          'went out ${circleTaka(tout)}. See all',
      child: CircleGlass(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Money with ${person.firstName}',
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                  ),
                ),
                Text('Last 6 months · See all', style: small),
                PNIcon(PNGlyph.chevronRight, size: 14, color: c.textSecondary),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Dot(c.kvPositive),
                Text('Came in  ', style: small),
                Text(circleTaka(tin), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                const SizedBox(width: 16),
                Dot(c.kvExpense),
                Text('Went out  ', style: small),
                Text(circleTaka(tout), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ],
            ),
            const SizedBox(height: 12),
            MonthBars(moves: h, months: book.months),
          ],
        ),
      ),
    );
  }
}

// ── "Nayana & You" ──

/// Every Split NOW money movement with one person, by month.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.book, required this.id});
  final CircleBook book;
  final String id;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  /// Months shown: 1, 3 or 6.
  int _months = 6;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.book,
    builder: (context, _) {
      final c = context.pn.colors;
      final book = widget.book;
      final p = book.person(widget.id);
      final f = p.firstName;
      final from = 6 - _months;
      final h = book.history(p.id).where((x) => x.month >= from).toList();
      final tin = h.where((x) => x.incoming).fold<num>(0, (a, x) => a + x.amount);
      final tout = h.where((x) => !x.incoming).fold<num>(0, (a, x) => a + x.amount);
      final byMonth = <int, List<CircleMove>>{};
      for (final x in h) {
        (byMonth[x.month] ??= []).add(x);
      }
      final months = book.months;
      Widget total(String label, num v, Color color) => Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Dot(color),
                Flexible(
                  child: Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(circleTaka(v), style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 22)),
          ],
        ),
      );
      return Column(
        children: [
          FlowHeader(title: f, accent: ' & You', onClose: null, onBack: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
              children: [
                Row(
                  children: [
                    for (final (n, label) in const [(1, 'This month'), (3, '3 months'), (6, '6 months')]) ...[
                      FlowChip(
                        label: label,
                        height: 34,
                        primary: _months == n,
                        onTap: () => setState(() => _months = n),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                CircleGlass(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          total('Came in from $f', tin, c.kvPositive),
                          total('Went out to $f', tout, c.kvExpense),
                        ],
                      ),
                      if (_months > 1) ...[
                        const SizedBox(height: 14),
                        MonthBars(moves: h, months: months, from: from),
                      ],
                    ],
                  ),
                ),
                if (h.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Nothing moved between you in this period.',
                      textAlign: TextAlign.center,
                      style: PNTypography.body.copyWith(color: c.textSecondary),
                    ),
                  ),
                for (final m in byMonth.keys.toList()..sort((a, b) => b.compareTo(a))) ...[
                  CircleLabel('${monthName(months[m])} ${months[m].year}'),
                  CircleGlass(
                    child: Column(
                      children: [
                        for (final (i, x) in byMonth[m]!.indexed) ...[
                          if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                          _MoveRow(book: book, move: x, month: months[m]),
                        ],
                      ],
                    ),
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    'Only money moved through Split NOW. Open requests are on $f’s profile.',
                    textAlign: TextAlign.center,
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _MoveRow extends StatelessWidget {
  const _MoveRow({required this.book, required this.move, required this.month});
  final CircleBook book;
  final CircleMove move;
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final x = move;
    final sign = x.incoming ? '+' : '−';
    final line = '${x.kind} · ${x.how} · ${x.day} ${monthName(month)}';
    return PNPressable(
      onTap: () {
        final ref = x.ref;
        if (ref == null) {
          HapticFeedback.selectionClick();
          showPNToast(context, 'Earlier demo history');
          return;
        }
        showPartDetails(context, book, book.part(ref));
      },
      scale: .99,
      semanticLabel: '${x.why}, $line, $sign${circleTaka(x.amount)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _Arrow(incoming: x.incoming, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(x.why, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                ],
              ),
            ),
            Text(
              '$sign${circleTaka(x.amount)}',
              style: PNTypography.bodySemi.copyWith(color: x.incoming ? c.kvPositive : c.textPrimary, fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
