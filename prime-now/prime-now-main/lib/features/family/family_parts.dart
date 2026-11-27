import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';

import '../onboarding/onboarding_ui.dart' show ObLabel, ObPage;
import '../settings/security_screen.dart' show showMpinCheck;
import '../transfer/done_step.dart' show SuccessDetail, SuccessPage, successDetail;
import '../transfer/flow_ui.dart' show flowAmber;
import '../transfer/transfer_data.dart' show group4;
import '../transfer/transfer_flow.dart' show receiptDateTime;
import 'family_data.dart';
import 'family_task_sheet.dart' show SheetTop;
import 'family_ui.dart';
import '../../brand/brand_config.dart';

/// Part 2's shared pieces: the amount stepper, the sheet with a sticky
/// footer, the view swap, paying from the parent's account, success pages
/// and the history sheet.

/// The − / + amount stepper: typeable, ৳ prefix, a fixed width so steppers
/// line up row to row. [max] caps it; [step] is each tap.
class AmountStepper extends StatefulWidget {
  const AmountStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.step = 100,
    this.min = 0,
    this.max,
    this.label = 'Amount',
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int step;
  final int min;
  final int? max;

  /// What it's for, for screen readers ("Raiha's share").
  final String label;

  /// The stepper's width, so columns align.
  static const width = 150.0;

  @override
  State<AmountStepper> createState() => _AmountStepperState();
}

class _AmountStepperState extends State<AmountStepper> {
  late final _text = TextEditingController(text: '${widget.value}');

  /// Leaving the field shows the value actually used (typing below the
  /// minimum is held at the minimum), so the field and buttons agree.
  late final FocusNode _focus = FocusNode()
    ..addListener(() {
      if (!_focus.hasFocus && _text.text != '${widget.value}') _text.text = '${widget.value}';
    });

  @override
  void didUpdateWidget(AmountStepper old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && _text.text != '${widget.value}') _text.text = '${widget.value}';
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  int _clamp(int v) => math.max(widget.min, widget.max == null ? v : math.min(v, widget.max!));

  void _nudge(int d) {
    HapticFeedback.selectionClick();
    final v = _clamp(widget.value + d);
    _text.text = '$v';
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget round(PNGlyph g, String label, VoidCallback? onTap) => PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: '$label, ${widget.label}',
      child: Opacity(
        opacity: onTap == null ? .35 : 1,
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: .12),
            border: Border.all(color: Colors.white.withValues(alpha: .2)),
          ),
          child: Center(child: PNIcon(g, size: 14, color: c.textPrimary)),
        ),
      ),
    );
    return SizedBox(
      width: AmountStepper.width,
      child: Row(
        children: [
          round(PNGlyph.minus, 'Less', widget.value - widget.step >= widget.min ? () => _nudge(-widget.step) : null),
          const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.black.withValues(alpha: .22),
                border: Border.all(color: Colors.white.withValues(alpha: .16)),
              ),
              child: Row(
                children: [
                  Text('৳', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      key: ValueKey('stepper-${widget.label}'),
                      controller: _text,
                      focusNode: _focus,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.right,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                      decoration: const InputDecoration.collapsed(hintText: '0'),
                      onChanged: (v) => widget.onChanged(_clamp(int.tryParse(v) ?? 0)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          round(
            PNGlyph.plus,
            'More',
            widget.max == null || widget.value + widget.step <= widget.max! ? () => _nudge(widget.step) : null,
          ),
        ],
      ),
    );
  }
}

/// A sheet's body that scrolls, with its main actions in a sticky footer.
class FamSheet extends StatelessWidget {
  const FamSheet({super.key, required this.child, this.footer});
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Flexible(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: SingleChildScrollView(child: child)),
        if (footer != null) ...[const SizedBox(height: 14), footer!],
      ],
    ),
  );
}

/// The footer's button pair: a quiet or destructive one, then the primary.
/// [secondary] alone or [primary] alone is full width.
class FooterPair extends StatelessWidget {
  const FooterPair({super.key, this.secondary, this.onSecondary, this.primary, this.onPrimary, this.danger = false});
  final String? secondary;
  final VoidCallback? onSecondary;
  final String? primary;
  final VoidCallback? onPrimary;

  /// The secondary is destructive (Decline, Stop goal, Turn off).
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final sec = secondary == null
        ? null
        : PNButton(
            label: secondary!,
            onPressed: onSecondary,
            variant: danger ? PNButtonVariant.danger : PNButtonVariant.secondary,
            size: PNButtonSize.lg,
            expand: true,
          );
    final pri = primary == null
        ? null
        : PNButton(label: primary!, onPressed: onPrimary, size: PNButtonSize.lg, expand: true);
    if (sec != null && pri != null) {
      return Row(
        children: [
          Expanded(child: sec),
          const SizedBox(width: 10),
          Expanded(child: pri),
        ],
      );
    }
    return sec ?? pri ?? const SizedBox.shrink();
  }
}

/// Swaps a sheet's view with a short slide, only when [view] changes: never
/// on a rebuild (typing, the mPIN opening). [back] slides the other way.
class ViewSwap extends StatelessWidget {
  const ViewSwap({super.key, required this.view, required this.child, this.back = false});
  final Object view;
  final Widget child;
  final bool back;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: PNMotion.base,
    switchInCurve: PNMotion.press,
    transitionBuilder: (w, a) {
      final incoming = w.key == ValueKey(view);
      final dir = back ? -1.0 : 1.0;
      return FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: Offset(.12 * dir * (incoming ? 1 : -1), 0), end: Offset.zero).animate(a),
          child: w,
        ),
      );
    },
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
    child: KeyedSubtree(key: ValueKey(view), child: child),
  );
}

/// Any payment from the parent's account: the low-balance alert (the
/// request stays waiting), then the mPIN. True once it may go.
Future<bool> payFromParent(BuildContext context, FamilyHost host, int amount, {required String line}) async {
  final f = host.family;
  final balance = host.account.balance;
  if (f.lowBalance || balance < amount) {
    final shown = f.lowBalance ? 60.0 : balance;
    f.setDemo(low: false);
    HapticFeedback.heavyImpact();
    final add = await showPNAlert(
      context,
      icon: PNGlyph.alertCircle,
      iconColor: flowAmber,
      title: 'Not enough to pay ${tk(amount)}',
      message: 'Your balance is ${tk(shown)}. Add money, then try again. It stays waiting for you.',
      confirmLabel: 'Add Money',
      cancelLabel: 'Later',
      stacked: true,
    );
    if (add == true && context.mounted) {
      closeSheets(context);
      host.onAddMoney();
    }
    return false;
  }
  return confirmMpin(context, line: line);
}

/// Closes every sheet (they're see-through routes) down to the page under them.
void closeSheets(BuildContext context) =>
    Navigator.of(context).popUntil((r) => r.isFirst || (r is TransitionRoute && r.opaque));

/// The app's mPIN sheet.
Future<bool> confirmMpin(BuildContext context, {required String line}) async =>
    await showMpinCheck(context,scrimAlpha: .5, line: line, glyph: PNGlyph.send, color: PNPalette.neon) == true;

String famRef() => 'FR${26286000 + math.Random().nextInt(999)}';

/// Closes the sheets over the page, then shows a success page in Transfer's
/// pattern. [to] is who received it (a child), or null for a summary page.
void famSuccess(
  BuildContext context,
  FamilyHost host, {
  required String title,
  required int amount,
  String? amountText,
  required String status,
  required List<SuccessDetail> details,
  Kid? to,
  String? toTitle,
  String? toDetail,
  Widget? toAvatar,
  bool share = true,
}) {
  final nav = Navigator.of(context);
  closeSheets(context);
  final ref = famRef();
  nav.push(
    CupertinoPageRoute<void>(
      builder: (ctx) => ObPage(
        child: SuccessPage(
          key: ValueKey(ref),
          title: title,
          amount: amount,
          amountText: amountText,
          status: status,
          fromName: host.profile.name,
          fromAccount: host.account.accountNo,
          toAvatar: toAvatar ?? (to == null ? const SizedBox.square(dimension: 40) : KidAvatar(to, size: 40)),
          toTitle: toTitle ?? to?.name ?? '',
          toDetail: toDetail ?? (to == null ? '' : 'Prime First Account · ${group4('29012230${to.account}')}'),
          details: [...details, successDetail('Date & time', receiptDateTime(DateTime.now()))],
          share: share,
          onDone: () => Navigator.of(ctx).maybePop(),
          shareName: '${Brand.app} $title $ref',
          shareText: '${Brand.app} · $title · $ref',
        ),
      ),
    ),
  );
}

SuccessDetail famDetail(String label, String value, {bool copy = false}) => successDetail(label, value, copy: copy);

/// "You", or the child.
Widget whoAvatar(FamilyState f, String who, {double size = 40}) => who == 'you'
    ? Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: .12),
          border: Border.all(color: Colors.white.withValues(alpha: .3)),
        ),
        child: Center(child: PNIcon(PNGlyph.user, size: size * .42, color: Colors.white)),
      )
    : KidAvatar(f.kid(who) ?? sampleKids.firstWhere((k) => k.id == who), size: size);

String whoName(FamilyState f, String who) =>
    who == 'you' ? 'You' : (f.kid(who)?.name ?? sampleKids.firstWhere((k) => k.id == who).name);

/// A person's colour for rings and bars: the children's shared ring colour,
/// or white for "you".
Color whoColor(FamilyState f, String who) => who == 'you' ? Colors.white : famRing;

/// A row in a history sheet.
typedef HistoryEntry = ({Widget leading, String title, String line, String amount, VoidCallback onTap});

/// The small "nothing here right now" card for a list that can be empty: a
/// line icon, what's missing and where it will show. Lighter than Family's
/// own first-time screen.
class EmptyCard extends StatelessWidget {
  const EmptyCard({super.key, required this.glyph, required this.title, required this.line});
  final PNGlyph glyph;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return MergeSemantics(
      child: FamGlass(
        child: Row(
          children: [
            PNGlassIcon(size: 40, child: PNIcon(glyph, size: 18, color: c.textPrimary)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One history pattern: the chip header, then records newest first (the
/// caller sorts them); each opens its full details on top, darkening again.
/// [empty] is the card shown when there's nothing yet.
Future<void> openHistorySheet(
  BuildContext context, {
  required String title,
  required List<HistoryEntry> rows,
  required ({PNGlyph glyph, String title, String line}) empty,
}) =>
    showFamSheet<void>(
      context,
      tall: true,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetTop(title),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                EmptyCard(glyph: empty.glyph, title: empty.title, line: empty.line)
              else
                FamGlass(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (final (i, r) in rows.indexed) ...[
                        if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                        PNPressable(
                          onTap: r.onTap,
                          scale: .99,
                          semanticLabel: '${r.title}, ${r.line}',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            child: Row(
                              children: [
                                r.leading,
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.title,
                                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5),
                                      ),
                                      Text(r.line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(r.amount, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                                const SizedBox(width: 4),
                                PNIcon(PNGlyph.chevronRight, size: 14, color: c.textSecondary),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );

/// "Active N ……… 🕒 History": the header of every Part 2 tab.
class ActiveHeader extends StatelessWidget {
  const ActiveHeader({super.key, required this.label, required this.count, required this.onHistory});
  final String label;
  final int count;
  final VoidCallback onHistory;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return FamSection(
      title: label,
      count: '$count',
      trailing: PNPressable(
        onTap: onHistory,
        semanticLabel: 'History',
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PNIcon(PNGlyph.clock, size: 15, color: c.textPrimary),
              const SizedBox(width: 6),
              Text('History', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small icon + text line (never boxed).
class NoteLine extends StatelessWidget {
  const NoteLine(this.text, {super.key, this.glyph = PNGlyph.info, this.italic = false});
  final String text;
  final PNGlyph glyph;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: PNIcon(glyph, size: 15, color: c.textSecondary)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: PNTypography.caption1.copyWith(
              color: c.textSecondary,
              fontSize: 13,
              fontStyle: italic ? FontStyle.italic : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// A label + value line in a details block.
class KvRow extends StatelessWidget {
  const KvRow(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Expanded(child: Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13))),
          Text(value, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Section label inside a sheet ("WHO PAYS IN").
class SheetLabel extends StatelessWidget {
  const SheetLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => trailing == null
      ? ObLabel(text)
      : Row(children: [Expanded(child: ObLabel(text)), trailing!]);
}
