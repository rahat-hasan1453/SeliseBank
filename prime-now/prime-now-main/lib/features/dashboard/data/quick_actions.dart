import '../../../design_system/design_system.dart';

/// Shortcuts the Quick actions widget can hold. Ones backed by an app use its
/// Figma glyph; the rest use a line glyph in the same white gradient.
enum QuickAction {
  pay('Pay', app: PNApp.pay),
  topup('Top Up', app: PNApp.topup),
  nowadvance('NOW Advance', app: PNApp.nowadvance),
  wegrow('WeGrow', app: PNApp.wegrow),
  bills('Bills', app: PNApp.upcoming, opens: PNApp.pay),
  addmoney('Add Money', app: PNApp.addmoney),
  statement('Statement', app: PNApp.statement),
  savings('Savings', app: PNApp.savings),
  circle('Split NOW', app: PNApp.circle),
  insurance('Insurance', glyph: PNGlyph.shield),
  donate('Donate', glyph: PNGlyph.heart),
  giftcard('Gift card', glyph: PNGlyph.gift);

  const QuickAction(this.label, {this.app, this.glyph, this.opens});

  final String label;

  /// App whose glyph this shortcut shows.
  final PNApp? app;
  final PNGlyph? glyph;
  final PNApp? opens;

  /// The name in a shortcut cell, which is icon-sized ("NOW Adv.").
  String get cellLabel => app != null && label == app!.label ? app!.shortLabel : label;

  /// The app a tap opens (with [label] as the action); null = not built yet.
  PNApp? get target => opens ?? app;

  /// The widget's default order (Design, Oct 2026).
  static const defaults = QuickAction.values;
}
