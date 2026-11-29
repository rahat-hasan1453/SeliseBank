import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/onboarding_ui.dart';
import '../transfer/done_step.dart' show ResultBrandRow;
import '../transfer/flow_ui.dart' show FlowChip;
import '../transfer/pin_sheet.dart';
import '../transfer/qr_scanner.dart';
import '../transfer/transfer_keypad.dart' show SlideToSend;
import 'circle_data.dart';
import 'circle_ui.dart';
import '../dashboard/data/latest_release.dart' show inLatest, latestRecord;
import '../transactions/data/transactions.dart' show TxnCategory;
import '../../brand/brand_config.dart';

/// Split NOW's sheets: a request's details, a group request, the pay sheet
/// and its receipt, Connect, your Split NOW QR and the demo controls.

/// The landing page's route name: "Back to Split NOW" returns to it.
const circleRoute = 'my-circle';

void _soon(BuildContext context, String what) => showPNToast(context, '$what · coming soon');

/// Back to Split NOW's landing, closing whatever is above it.
void backToCircle(BuildContext context) =>
    Navigator.of(context).popUntil((r) => r.settings.name == circleRoute || r.isFirst);

/// A tapped request: an ask sent to the customer opens the pay sheet (Pay,
/// Give or Lend, with Decline); a loan to pay back opens it as "Pay back";
/// everything else opens its details. From history, always the details.
Future<void> openPart(BuildContext context, CircleBook book, CirclePart r, {bool details = false}) {
  if (!details && r.to == me && r.state == PartState.open) {
    final verb = switch (r.kind) {
      CircleKind.borrow => PayVerb.lend,
      CircleKind.contrib => PayVerb.give,
      CircleKind.spend => PayVerb.pay,
    };
    return showPaySheet(context, book, book.payPlan(r.by, [r], verb, decline: r));
  }
  if (!details && r.isLoan && r.mine && r.state == PartState.lent) {
    return showPaySheet(context, book, book.payPlan(r.to, [r], PayVerb.payBack));
  }
  return showPartDetails(context, book, r);
}

/// An activity card: a group the customer sent opens the group sheet.
Future<void> openCard(BuildContext context, CircleBook book, List<CirclePart> rs) =>
    rs.length > 1 ? showGroupSheet(context, book, rs.first.group) : openPart(context, book, rs.first);

// ── Pieces ──

/// "Spending · You Requested", the amount and a word under it.
class _SheetHead extends StatelessWidget {
  const _SheetHead({required this.kind, required this.side, required this.amount, required this.word, this.color});
  final CircleKind kind;
  final String side;
  final num amount;
  final String word;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: Colors.white.withValues(alpha: c.isDark ? .1 : .5),
            border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .2 : .7)),
          ),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: kind.short,
                  style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: ' · $side'),
              ],
            ),
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
        ),
        const SizedBox(height: 10),
        Text(circleTaka(amount), style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 34)),
        const SizedBox(height: 4),
        Text(
          word.toUpperCase(),
          style: PNTypography.caption2Medium.copyWith(
            color: color ?? c.textSecondary,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// A small label, then a person: their face, name and Prime NOW number.
class _PersonBlock extends StatelessWidget {
  const _PersonBlock({required this.label, required this.person});
  final String label;
  final CirclePerson person;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
        const SizedBox(height: 8),
        Row(
          children: [
            CircleFace(person, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Row(
                    children: [
                      const PnMark(size: 13),
                      const SizedBox(width: 4),
                      Text(
                        '${Brand.app} •• ${person.last4}',
                        style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// "Credit Account" / "Send From": the customer's Transaction Account.
class _AccountBlock extends StatelessWidget {
  const _AccountBlock({required this.label, required this.account});
  final String label;
  final String account;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
        const SizedBox(height: 4),
        Row(
          children: [
            PnMark(size: 14, color: c.kvPositive),
            const SizedBox(width: 6),
            Text(account, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14)),
          ],
        ),
      ],
    );
  }
}

/// Label left, value right.
class _Kv extends StatelessWidget {
  const _Kv(this.k, this.v, {this.divider = true});
  final String k;
  final String v;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        if (divider) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(k, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  v,
                  textAlign: TextAlign.right,
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13, letterSpacing: 0),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Share Details" / "Share Receipt": a small glass chip, centred.
class _ShareChip extends StatelessWidget {
  const _ShareChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: FlowChip(label: label, icon: PNGlyph.share, onTap: () => _soon(context, 'Share')),
  );
}

/// The sheet's body scrolls when it's taller than the screen allows.
Widget _scrolling(BuildContext context, {required List<Widget> body, List<Widget> bottom = const []}) => ConstrainedBox(
  // Below the status bar too, so a long sheet scrolls instead of spilling off the bottom.
  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .84 - MediaQuery.paddingOf(context).top),
  child: Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Flexible(
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: body),
        ),
      ),
      ...bottom,
    ],
  ),
);

// ── Request details ──

/// A request's details: the chip, amount and status word; who, the account,
/// type, reason and dates; Share Details; and what can be done. [onBack]:
/// opened from a group, with Back to it.
Future<void> showPartDetails(BuildContext context, CircleBook book, CirclePart r, {VoidCallback? onBack}) =>
    showGlassSheet<void>(
      context,
      builder: (ctx) => _Details(book: book, part: r, page: context, onBack: onBack),
    );

class _Details extends StatelessWidget {
  const _Details({required this.book, required this.part, required this.page, this.onBack});
  final CircleBook book;
  final CirclePart part;

  /// The page under the sheet: what opens next opens from it.
  final BuildContext page;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = part;
    final p = book.person(r.other);
    final f = p.firstName;
    final st = r.state;
    final word = r.word;
    final whoLabel = r.mine
        ? (r.isLoan
              ? (st == PartState.paid ? 'Paid Back To' : 'Requested From')
              : (st == PartState.paid ? 'Paid By' : 'Requested To'))
        : (r.isLoan && st == PartState.lent ? 'Lent To' : 'Requested By');
    final doneLabel = switch (st) {
      PartState.paid => r.mine && !r.isLoan ? 'Received on' : 'Paid on',
      PartState.declined => 'Declined on',
      PartState.lent => 'Lent on',
      _ => null,
    };
    void close() => Navigator.of(context).pop();
    void toast(String m) => showPNToast(page, m);

    final notes = <(PNGlyph?, String)>[];
    final actions = <Widget>[];
    if (r.mine && st == PartState.open) {
      actions.add(
        PNTextButton(
          label: 'Cancel Request',
          color: c.danger,
          onTap: () async {
            final ok = await showPNAlert(
              context,
              title: 'Cancel this request?',
              message: 'It’s withdrawn and leaves everyone’s totals.',
              cancelLabel: 'Keep it',
              confirmLabel: 'Cancel request',
              destructive: true,
            );
            if (ok != true || !context.mounted) return;
            close();
            book.cancel([r]);
            toast('Request cancelled');
          },
        ),
      );
    } else if (r.mine && st == PartState.declined) {
      actions.add(
        ObPrimaryButton(
          label: 'Request Again',
          onTap: () {
            close();
            book.again(r);
            toast('Sent to $f again');
          },
        ),
      );
    } else if (!r.mine && r.isLoan && st == PartState.lent) {
      notes.add((PNGlyph.info, 'In your Coming In until $f pays it back.'));
    }

    return _scrolling(
      context,
      body: [
        if (onBack != null)
          Align(
            alignment: Alignment.centerLeft,
            child: PNPressable(
              onTap: () {
                close();
                onBack!();
              },
              semanticLabel: 'Back',
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 0, 12, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PNIcon(PNGlyph.chevronLeft, size: 18, color: c.textPrimary),
                    const SizedBox(width: 4),
                    Text('Back', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  ],
                ),
              ),
            ),
          ),
        _SheetHead(
          kind: r.kind,
          side: r.mine ? 'You Requested' : 'Requested By',
          amount: r.amount,
          word: word?.label ?? '',
          color: word == null ? null : tagColor(context, word),
        ),
        const SizedBox(height: 16),
        CircleGlass(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _PersonBlock(label: whoLabel, person: p),
              if (r.mine) ...[
                const SizedBox(height: 12),
                _AccountBlock(label: 'Credit Account', account: book.ownAccount),
              ],
              const SizedBox(height: 8),
              _Kv('Request Type', r.kind.title),
              _Kv('Reason', r.why),
              _Kv('Requested on', circleDate(r.date)),
              if (doneLabel != null) _Kv(doneLabel, circleDate(r.date2 ?? book.now)),
            ],
          ),
        ),
        if (notes.isNotEmpty) ...[const SizedBox(height: 14), InfoLines(notes)],
        const SizedBox(height: 12),
        const _ShareChip('Share Details'),
        const SizedBox(height: 6),
        ...actions,
      ],
    );
  }
}

// ── A group request ──

/// A request the customer sent to several people: each person's part (tap
/// for its details, with Back), the request's details, and Cancel for those
/// who haven't acted.
Future<void> showGroupSheet(BuildContext context, CircleBook book, int group) => showGlassSheet<void>(
  context,
  builder: (ctx) => ListenableBuilder(
    listenable: book,
    builder: (ctx, _) {
      final c = ctx.pn.colors;
      final rs = book.groupParts(group);
      if (rs.isEmpty) return const SizedBox();
      final r0 = rs.first;
      final open = rs.where((r) => r.state == PartState.open).toList();
      return _scrolling(
        ctx,
        body: [
          _SheetHead(kind: r0.kind, side: 'You Requested', amount: sumOf(rs), word: 'Requested Amount'),
          const CircleLabel('Request Status', top: 16),
          CircleGlass(
            child: Column(
              children: [
                for (final (i, r) in rs.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                  _GroupLine(
                    book: book,
                    part: r,
                    onTap: () {
                      Navigator.of(ctx).pop();
                      showPartDetails(context, book, r, onBack: () => showGroupSheet(context, book, group));
                    },
                  ),
                ],
              ],
            ),
          ),
          const CircleLabel('Request Details', top: 16),
          ReadOut([('Request Type', r0.kind.title), ('Reason', r0.why), ('Requested on', circleDate(r0.date))]),
          if (open.isNotEmpty)
            PNTextButton(
              label: 'Cancel for those who haven’t ${r0.isLoan ? 'lent' : 'paid'} (${open.length})',
              color: c.danger,
              onTap: () async {
                final ok = await showPNAlert(
                  ctx,
                  title: open.length == 1 ? 'Cancel this request?' : 'Cancel for ${open.length} people?',
                  message: open.length == 1
                      ? 'It’s withdrawn and leaves everyone’s totals.'
                      : 'It’s withdrawn for those who haven’t acted yet. '
                            'What’s already paid or lent stays as it is.',
                  cancelLabel: 'Keep it',
                  confirmLabel: 'Cancel request',
                  destructive: true,
                );
                if (ok != true || !ctx.mounted) return;
                final last = open.length == rs.length;
                book.cancel(open);
                if (last) Navigator.of(ctx).pop();
                showPNToast(context, 'Cancelled for those who hadn’t ${r0.isLoan ? 'lent' : 'paid'}');
              },
            ),
        ],
      );
    },
  ),
);

class _GroupLine extends StatelessWidget {
  const _GroupLine({required this.book, required this.part, required this.onTap});
  final CircleBook book;
  final CirclePart part;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = book.person(part.to);
    final tag = part.tag;
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: '${part.direction}, ${p.firstName}, ${tag?.label ?? ''}, ${circleTaka(part.amount)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(part.direction, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
                  Row(
                    children: [
                      Text(p.firstName, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                      Text(
                        ' · A/C …${p.last4}',
                        style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                ?(tag == null ? null : CircleTagPill(tag)),
                const SizedBox(height: 3),
                Text(circleTaka(part.amount), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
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

// ── Pay ──

/// Pay Now, Pay Your Side, Even Up: tick what to pay (full amounts only),
/// from the Transaction Account, slide, PIN, then the receipt.
Future<void> showPaySheet(BuildContext context, CircleBook book, PayPlan plan) => showGlassSheet<void>(
  context,
  builder: (_) => _PaySheet(book: book, plan: plan, page: context),
);

class _PaySheet extends StatefulWidget {
  const _PaySheet({required this.book, required this.plan, required this.page});
  final CircleBook book;
  final PayPlan plan;
  final BuildContext page;

  @override
  State<_PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<_PaySheet> {
  CircleBook get _book => widget.book;
  PayPlan get _plan => widget.plan;

  String get _title {
    final f = _book.person(_plan.person).firstName;
    return switch (_plan.verb) {
      PayVerb.evenUp => 'Even up with $f',
      PayVerb.payBack => 'Pay $f back',
      PayVerb.lend => 'Lend to $f',
      PayVerb.give => 'Give to $f',
      PayVerb.pay => 'Pay $f',
    };
  }

  Future<void> _slid() async {
    final total = _book.payTotal(_plan);
    final ok = await showPinSheet(context, amount: total.round(), verb: _plan.verb.pin);
    if (ok != true || !mounted) return;
    final lend = !_plan.evenUp && _plan.items.where((r) => _plan.on.contains(r.id)).every((r) => r.isLoanAsk);
    final notes = _plan.evenUp
        ? 'Even up'
        : _plan.items.where((r) => _plan.on.contains(r.id)).map((r) => r.why).join(', ');
    _book.pay(_plan);
    if (inLatest && total > 0) {
      latestRecord(
        name: _book.person(_plan.person).name,
        channel: 'Split NOW',
        category: TxnCategory.circle,
        amount: total.toDouble(),
      );
    }
    Navigator.of(context).pop();
    final page = widget.page;
    if (!page.mounted) return;
    final p = _book.person(_plan.person);
    Navigator.of(page).push(
      CupertinoPageRoute<void>(
        builder: (_) => ObPage(
          child: CircleMoment(
            title: _plan.evenUp ? 'Evened' : (lend ? 'Money' : 'Payment'),
            accent: _plan.evenUp ? ' up' : ' sent',
            text: _plan.evenUp
                ? 'Split bills and contributions between you are settled, both ways.'
                : '${circleTaka(total)} sent to ${p.firstName}.',
            note: lend ? 'Now in your Coming In until ${p.firstName} pays it back.' : null,
            rows: [
              ('Amount', circleTaka(total)),
              ('From', _book.ownAccount),
              ('To', '${p.name} •• ${p.last4}'),
              ('Transaction ID', transactionId(_book.now)),
              ('Notes', notes),
              ('Date & Time', circleStamp(_book.now)),
            ],
            share: 'Share Receipt',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = _book.person(_plan.person);
    final total = _book.payTotal(_plan);
    final decline = _plan.decline;
    return _scrolling(
      context,
      body: [
        Text(_title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 12),
        CircleGlass(
          padding: const EdgeInsets.all(14),
          child: _PersonBlock(label: 'Send To', person: p),
        ),
        const SizedBox(height: 10),
        _plan.evenUp ? _even(context, p) : _items(context, p),
        const SizedBox(height: 10),
        CircleGlass(
          padding: const EdgeInsets.all(14),
          child: _AccountBlock(label: 'Send From', account: _book.ownAccount),
        ),
        const SizedBox(height: 12),
      ],
      bottom: [
        Opacity(
          opacity: total > 0 ? 1 : .4,
          child: IgnorePointer(
            ignoring: total == 0,
            child: SlideToSend(
              key: ValueKey(total),
              label: 'Slide to ${_plan.verb.slide} ${circleTaka(total)}',
              onComplete: _slid,
            ),
          ),
        ),
        if (decline != null)
          PNTextButton(
            label: 'Decline',
            color: c.danger,
            onTap: () async {
              final ok = await showPNAlert(
                context,
                title: 'Decline ${p.firstName}’s request?',
                message:
                    '${circleTaka(decline.amount)} for ${decline.why}. ${p.firstName} will see it’s declined, '
                    'and it leaves your Going Out.',
                cancelLabel: 'Keep it',
                confirmLabel: 'Decline',
                destructive: true,
              );
              if (ok != true || !context.mounted) return;
              Navigator.of(context).pop();
              _book.decline(decline);
              if (widget.page.mounted) showPNToast(widget.page, 'Declined');
            },
          ),
      ],
    );
  }

  /// Payments, repayments and loans to give, each ticked or not; the total
  /// at the bottom.
  Widget _items(BuildContext context, CirclePerson p) {
    final items = _plan.items;
    final groups = [
      (
        'Payments',
        [
          for (final r in items)
            if (!r.isLoan) r,
        ],
      ),
      (
        'Repayments',
        [
          for (final r in items)
            if (r.isLoan && !r.isLoanAsk) r,
        ],
      ),
      (
        'Loans to give',
        [
          for (final r in items)
            if (r.isLoanAsk) r,
        ],
      ),
    ].where((g) => g.$2.isNotEmpty).toList();
    final many = groups.length > 1;
    return CircleGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 4),
          for (final (h, rs) in groups) ...[
            if (many) Padding(padding: const EdgeInsets.fromLTRB(14, 8, 14, 0), child: CircleLabel(h, top: 0)),
            for (final r in rs)
              _PayItem(
                part: r,
                ticked: _plan.on.contains(r.id),
                onTap: items.length > 1
                    ? () => setState(() => _plan.on.contains(r.id) ? _plan.on.remove(r.id) : _plan.on.add(r.id))
                    : null,
              ),
            if (h == 'Loans to give')
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                child: InfoLines([
                  (PNGlyph.info, 'Lending moves it to your Coming In until ${p.firstName} pays it back.'),
                ]),
              ),
          ],
          _TotalRow(total: _book.payTotal(_plan)),
        ],
      ),
    );
  }

  Widget _even(BuildContext context, CirclePerson p) {
    final f = p.firstName;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CircleGlass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Column(
                  children: [
                    _Kv('Coming in from $f', circleTaka(sumOf(_book.evenIn(p.id))), divider: false),
                    _Kv('Going out to $f', circleTaka(sumOf(_book.evenOut(p.id)))),
                  ],
                ),
              ),
              _TotalRow(total: _book.payTotal(_plan)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const InfoLines([(PNGlyph.info, 'Loans aren’t part of Even Up. Lend or repay them on their own.')]),
      ],
    );
  }
}

/// One thing to pay, with its tick box when there's a choice.
class _PayItem extends StatelessWidget {
  const _PayItem({required this.part, required this.ticked, required this.onTap});
  final CirclePart part;
  final bool ticked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = part;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        children: [
          if (onTap != null) ...[TickBox(on: ticked), const SizedBox(width: 12)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.kind.short, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5)),
                Text(
                  r.why,
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontStyle: FontStyle.italic),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(circleTaka(r.amount), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14)),
              Text(circleDay(r.date), style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
    if (onTap == null) return row;
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: '${r.kind.short}, ${r.why}, ${circleTaka(r.amount)}${ticked ? ', ticked' : ''}',
      child: row,
    );
  }
}

/// A square tick box (green when ticked).
class TickBox extends StatelessWidget {
  const TickBox({super.key, required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: on ? c.kvPositive : Colors.transparent,
        border: Border.all(color: on ? c.kvPositive : c.textPrimary.withValues(alpha: .45), width: 2),
      ),
      child: on ? const Center(child: PNIcon(PNGlyph.check, size: 14, color: PNPalette.ink, stroke: 3)) : null,
    );
  }
}

/// "Total to Pay", flush at the bottom of its card.
class _TotalRow extends StatelessWidget {
  const _TotalRow({required this.total});
  final num total;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      color: c.kvExpense.withValues(alpha: .16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Text('Total to Pay', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          ),
          Text(circleTaka(total), style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 17)),
        ],
      ),
    );
  }
}

/// A demo transaction ID from the time.
String transactionId(DateTime t) =>
    'AC${(t.millisecondsSinceEpoch ~/ 1000).toRadixString(16).toUpperCase().padLeft(10, '0')}';

/// A finished moment: the ✓, "Payment sent" (green accent), a line, the
/// readout, Share, and Back to Split NOW.
class CircleMoment extends StatelessWidget {
  const CircleMoment({
    super.key,
    required this.title,
    required this.accent,
    required this.text,
    required this.rows,
    required this.share,
    this.note,
    this.sub = const {},
  });
  final String title;
  final String accent;
  final String text;
  final List<(String, String)> rows;

  /// Rows indented under the one before ("Nayana Rahman ৳1,500").
  final Set<int> sub;
  final String share;

  /// An info line under the amount ("Now in your Coming In…").
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 70, PNSpace.edge, 16),
            child: SpringInColumn(
              children: [
                const ObCheck(),
                const SizedBox(height: 22),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: title),
                      TextSpan(
                        text: accent,
                        style: TextStyle(color: c.accentWord),
                      ),
                    ],
                  ),
                  textAlign: TextAlign.center,
                  style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 32, height: 1.15),
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: PNTypography.body.copyWith(color: c.textSecondary),
                ),
                const SizedBox(height: 18),
                CircleGlass(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Column(
                    children: [
                      const ResultBrandRow(), // the receipt header, as on every result
                      for (final (i, (k, v)) in rows.indexed)
                        sub.contains(i)
                            ? Padding(padding: const EdgeInsets.only(left: 12), child: _Kv(k, v))
                            : i == 0
                            ? _AmountKv(k, v)
                            : _Kv(k, v),
                    ],
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 12),
                  InfoLines([(PNGlyph.info, note!)]),
                ],
                const SizedBox(height: 14),
                _ShareChip(share),
              ],
            ),
          ),
        ),
        ObDock(primary: 'Back to Split NOW', onPrimary: () => backToCircle(context)),
      ],
    );
  }
}

/// The first readout row: its amount in green.
class _AmountKv extends StatelessWidget {
  const _AmountKv(this.k, this.v);
  final String k;
  final String v;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(k, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          ),
          Text(v, style: PNTypography.bodySemi.copyWith(color: c.kvPositive, fontSize: 15)),
        ],
      ),
    );
  }
}

/// Children that rise in together.
class SpringInColumn extends StatelessWidget {
  const SpringInColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}

// ── Connect ──

/// The scanner ("Scan to Connect"), then the person it found with "Add to my
/// circle" / "Scan again". Adding connects you both (mutual); someone
/// already in the circle isn't added twice. Returns them, or null.
Future<CirclePerson?> connectSomeone(BuildContext context, CircleBook book) async {
  while (context.mounted) {
    final q = await showQrScanner(
      context,
      title: 'Scan to Connect',
      hint: 'Point your camera at their ${Brand.app} QR code. You’ll find it in their app under My QR.',
      manual: false,
      primeNowOnly: true,
      sample: 'primenow://pay?ac=290122304471&name=ARNOB%20CHOWDHURY&bank=Prime%20Bank',
    );
    if (q == null || !context.mounted) return null;
    // Your own QR: say so, and stay where you were.
    if (q.account.endsWith(book.owner.last4)) {
      showPNToast(context, 'That’s your own QR. Scan theirs to connect.');
      return null;
    }
    final again = await showGlassSheet<bool>(context, builder: (ctx) => const _Found());
    if (again == true) continue;
    if (again == null || !context.mounted) return null;
    return book.connect().person;
  }
  return null;
}

/// The person the demo scanner found. True: scan again; false: add.
class _Found extends StatelessWidget {
  const _Found();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = CirclePerson(id: 'arnob', name: 'Arnob Chowdhury', last4: '4471', color: circleColors[6]);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Found on ${Brand.app}', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 12),
        CircleGlass(
          padding: const EdgeInsets.all(14),
          child: _PersonBlock(label: 'Connect with', person: p),
        ),
        const SizedBox(height: 10),
        Text('You’ll both see each other in Split NOW.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 14),
        ObPrimaryButton(label: 'Connect', onTap: () => Navigator.of(context).pop(false)),
        PNTextButton(label: 'Scan again', onTap: () => Navigator.of(context).pop(true)),
      ],
    );
  }
}

/// Connect from Split NOW: the toast says who you're connected with.
Future<CirclePerson?> connectWithToast(BuildContext context, CircleBook book) async {
  final before = {for (final p in book.people) p.id};
  final p = await connectSomeone(context, book);
  if (p == null || !context.mounted) return null;
  showPNToast(
    context,
    before.contains(p.id) ? 'You’re already connected with ${p.firstName}' : 'You’re connected with ${p.firstName}',
  );
  return p;
}

// ── Demo ──

/// Press and hold "Split NOW": the one demo switch, "New to Split NOW".
Future<void> showCircleDemo(BuildContext context, CircleBook book) => showGlassSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(width: 8),
            const _DemoOnly(),
          ],
        ),
        const SizedBox(height: 12),
        CircleGlass(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('New to Split NOW', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                    Text(
                      'Someone opening Split NOW for the first time',
                      style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              CupertinoSwitch(
                value: book.empty,
                onChanged: (on) {
                  // Starts the demo over, then shows it.
                  book.setEmpty(on);
                  Navigator.of(ctx).pop();
                },
              ),
            ],
          ),
        ),
      ],
    );
  },
);

class _DemoOnly extends StatelessWidget {
  const _DemoOnly();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: const Color(0x80F5A524)),
    ),
    child: Text('Demo only', style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10)),
  );
}
