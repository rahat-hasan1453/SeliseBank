import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../transfer/flow_ui.dart';
import 'holding_row.dart';
import 'savings_data.dart';
import 'savings_detail_screen.dart';
import 'savings_open_screen.dart';

/// The account savings are paid from and into.
typedef SavingsFrom = ({double balance, String name, String account});

const defaultSavingsFrom = (balance: 86000.35, name: 'Mariah Khatun', account: '290122309621');

/// Slides up, like the other flows opened from Home.
Route<T> savingsSheetRoute<T>(Widget child) => PageRouteBuilder<T>(
  transitionDuration: PNMotion.sheetIn,
  reverseTransitionDuration: PNMotion.base,
  pageBuilder: (_, a, _) => SlideTransition(
    position: Tween(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
    child: child,
  ),
);

/// "How do you want to save?". Its success screen's View deposit calls
/// [onView] with the new savings (null: back to where it was opened).
Future<void> openSavingsHub(
  BuildContext context, {
  required SavingsBook book,
  required SavingsFrom from,
  void Function(SavingsHolding)? onView,
}) => Navigator.of(context).push(
  savingsSheetRoute(
    SavingsOpenScreen(
      balance: from.balance,
      fromName: from.name,
      fromAccount: from.account,
      book: book,
      onView: onView,
    ),
  ),
);

/// A savings' detail, pushed sideways. [pay] starts on Pay now.
Future<void> openSavingsDetail(
  BuildContext context,
  SavingsHolding h, {
  required SavingsBook book,
  required SavingsFrom from,
  bool pay = false,
}) => Navigator.of(context).push(
  CupertinoPageRoute(
    builder: (_) => SavingsDetailScreen(holding: h, book: book, from: from, startPay: pay),
  ),
);

/// My Savings: the total of what's running (hidden until the eye), then
/// Running · Matured (matured and closed: paid out to the account already),
/// each savings as a row (tap for its detail), and "Open new
/// savings" (also the "+"), which opens the hub.
class MySavingsScreen extends StatefulWidget {
  const MySavingsScreen({super.key, required this.book, this.from = defaultSavingsFrom});

  final SavingsBook book;
  final SavingsFrom from;

  @override
  State<MySavingsScreen> createState() => _MySavingsScreenState();
}

enum _Tab { running, matured }

class _MySavingsScreenState extends State<MySavingsScreen> {
  var _tab = _Tab.running;
  bool _shown = false;

  SavingsBook get _book => widget.book;

  void _openNew() => openSavingsHub(
    context,
    book: _book,
    from: widget.from,
    onView: (h) {
      Navigator.of(context).pop();
      _openDetail(h);
    },
  );

  void _openDetail(SavingsHolding h) => openSavingsDetail(context, h, book: _book, from: widget.from);

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _book,
              builder: (context, _) {
                final rows = switch (_tab) {
                  _Tab.running => _book.running,
                  _Tab.matured => _book.matured,
                };
                final noneRunning = _tab == _Tab.running && rows.isEmpty;
                return Column(
                  children: [
                    _header(),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 24),
                        children: [
                          SavingsTotal(
                            total: _book.totalSaved,
                            interest: _book.interestSoFar,
                            shown: _shown,
                            onToggle: () => setState(() => _shown = !_shown),
                          ),
                          const SizedBox(height: 18),
                          PNTabTrack<_Tab>(
                            value: _tab,
                            onChanged: (t) => setState(() => _tab = t),
                            items: [
                              (value: _Tab.running, label: 'Running', count: _book.running.length),
                              (value: _Tab.matured, label: 'Matured', count: _book.matured.length),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (rows.isEmpty)
                            _Empty(
                              title: switch (_tab) {
                                _Tab.running => 'No running savings',
                                _Tab.matured => 'Nothing has matured yet',
                              },
                              onOpen: noneRunning ? _openNew : null,
                            )
                          else
                            for (final h in rows)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: SpringIn(
                                  child: HoldingRow(holding: h, today: _book.today, onTap: () => _openDetail(h)),
                                ),
                              ),
                        ],
                      ),
                    ),
                    // Docked bare, like every screen's lone primary action.
                    if (!noneRunning)
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
                        child: PNButton(
                          label: 'Open new savings',
                          icon: PNGlyph.plus,
                          size: PNButtonSize.lg,
                          expand: true,
                          onPressed: _openNew,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
    child: SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircleButton(
              icon: PNGlyph.close,
              label: 'Close',
              size: 44,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          const PNAccentTitle('My', ' Savings', large: true, onHero: true),
          Align(
            alignment: Alignment.centerRight,
            child: GlassCircleButton(icon: PNGlyph.plus, label: 'Open new savings', size: 44, onTap: _openNew),
          ),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.title, this.onOpen});
  final String title;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 48),
      child: Column(
        children: [
          Text(title, style: PNTypography.title.copyWith(color: c.textPrimary)),
          if (onOpen != null) ...[
            const SizedBox(height: 6),
            Text(
              'Put money away once, or save every month.',
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 220,
              child: PNButton(label: 'Open new savings', icon: PNGlyph.plus, expand: true, onPressed: onOpen),
            ),
          ],
        ],
      ),
    );
  }
}
