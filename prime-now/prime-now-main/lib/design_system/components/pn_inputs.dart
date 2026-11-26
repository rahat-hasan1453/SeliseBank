import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_icons.dart';
import 'pn_pressable.dart';

/// Text field on the grouped-list surface: r16, hairline, violet focus ring.
class PNTextField extends StatefulWidget {
  const PNTextField({
    super.key,
    this.label,
    this.hint,
    this.controller,
    this.keyboardType,
    this.inputFormatters,
    this.prefix,
    this.suffix,
    this.errorText,
    this.helperText,
    this.onChanged,
    this.autofocus = false,
    this.textInputAction,
    this.onSubmitted,
    this.autocorrect = true,
  });

  final String? label;
  final String? hint;
  final TextEditingController? controller;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? prefix;
  final Widget? suffix;
  final String? errorText;
  final String? helperText;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  /// Off for searches (biller names aren't words).
  final bool autocorrect;

  @override
  State<PNTextField> createState() => _PNTextFieldState();
}

class _PNTextFieldState extends State<PNTextField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final error = widget.errorText != null;
    final border = error ? c.danger : (_focus.hasFocus ? c.link : c.groupBorder);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x1_5),
            child: Text(widget.label!, style: PNTypography.label.copyWith(color: c.textSecondary)),
          ),
        AnimatedContainer(
          duration: PNMotion.fast,
          curve: PNMotion.press,
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: PNSpace.x4),
          decoration: BoxDecoration(
            color: c.groupFill,
            borderRadius: BorderRadius.circular(PNRadius.md),
            border: Border.all(color: border, width: _focus.hasFocus || error ? 1.5 : 1),
            boxShadow: _focus.hasFocus
                ? [BoxShadow(color: c.link.withValues(alpha: .12), blurRadius: 0, spreadRadius: 3)]
                : null,
          ),
          child: Row(
            children: [
              if (widget.prefix != null) ...[widget.prefix!, const SizedBox(width: PNSpace.x2)],
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  keyboardType: widget.keyboardType,
                  inputFormatters: widget.inputFormatters,
                  onChanged: widget.onChanged,
                  textInputAction: widget.textInputAction,
                  onSubmitted: widget.onSubmitted,
                  autocorrect: widget.autocorrect,
                  cursorColor: c.link,
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: widget.hint,
                    hintStyle: PNTypography.body.copyWith(color: c.textSecondary.withValues(alpha: .7)),
                  ),
                ),
              ),
              if (widget.suffix != null) widget.suffix!,
            ],
          ),
        ),
        if (error || widget.helperText != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: PNSpace.x1_5),
            child: Text(
              widget.errorText ?? widget.helperText!,
              style: PNTypography.caption2.copyWith(color: error ? c.danger : c.textSecondary),
            ),
          ),
      ],
    );
  }
}

/// Wraps a search field: a tap anywhere outside it (and outside the keyboard)
/// closes the keyboard, on lift, so the same tap still does what it lands on:
/// a row tapped with the keyboard up opens in one tap. The field and anything
/// inside this (a clear ✕) count as inside.
class PNDismissKeyboardOutside extends StatelessWidget {
  const PNDismissKeyboardOutside({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TapRegion(
    groupId: EditableText,
    onTapUpOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
    child: child,
  );
}

/// Segmented control (`.sizes` in the long-press menu): equal tiles, active = CTA gradient.
class PNSegmented<T> extends StatelessWidget {
  const PNSegmented({super.key, required this.items, required this.value, required this.onChanged});

  final List<({T value, String label, PNGlyph? icon})> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: PNSpace.x2),
          Expanded(
            child: PNPressable(
              onTap: () => onChanged(items[i].value),
              scale: .95,
              semanticLabel: items[i].label,
              child: AnimatedContainer(
                duration: PNMotion.fast,
                height: items[i].icon == null ? 40 : 56,
                decoration: BoxDecoration(
                  gradient: items[i].value == value ? c.primaryGradient : null,
                  color: items[i].value == value ? null : c.tintFill,
                  borderRadius: BorderRadius.circular(PNRadius.md),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (items[i].icon != null) ...[
                      PNIcon(items[i].icon!, size: 20, color: items[i].value == value ? c.primaryInk : c.textSecondary),
                      const SizedBox(height: 5),
                    ],
                    Text(
                      items[i].label,
                      style: PNTypography.caption2Medium.copyWith(
                        color: items[i].value == value ? c.primaryInk : c.textSecondary,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Page tabs ("Running 3 · Matured 1 · Closed 1"): one dark glass track
/// with the selected tab on a primary-gradient thumb that slides between
/// them. For a page's own tabs; sheets keep [PNSegmented].
class PNTabTrack<T> extends StatelessWidget {
  const PNTabTrack({super.key, required this.items, required this.value, required this.onChanged});

  /// Each tab: its name and, optionally, a count shown after it.
  final List<({T value, String label, int? count})> items;
  final T value;
  final ValueChanged<T> onChanged;

  static const _height = 44.0;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final selected = items.indexWhere((i) => i.value == value).clamp(0, items.length - 1);
    return Container(
      height: _height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: Colors.black.withValues(alpha: .18),
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / items.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: PNMotion.base,
                curve: PNMotion.press,
                left: w * selected,
                top: 0,
                bottom: 0,
                width: w,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: c.primaryGradient,
                    boxShadow: c.primaryShadow,
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, item) in items.indexed)
                    Expanded(
                      child: PNPressable(
                        onTap: () {
                          if (i != selected) HapticFeedback.selectionClick();
                          onChanged(item.value);
                        },
                        scale: .97,
                        semanticLabel: [item.label, ?item.count?.toString(), if (i == selected) 'selected'].join(', '),
                        child: Center(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: item.label),
                                if (item.count != null)
                                  TextSpan(
                                    text: '  ${item.count}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      color: (i == selected ? c.primaryInk : c.textSecondary).withValues(alpha: .75),
                                    ),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            style: PNTypography.caption1Semi.copyWith(
                              color: i == selected ? c.primaryInk : c.textSecondary,
                              fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Icon-only picker (iOS widget size row): selected item sits on a tinted tile.
class PNIconPicker<T> extends StatelessWidget {
  const PNIconPicker({super.key, required this.items, required this.value, required this.onChanged});

  final List<({T value, PNGlyph icon, String label})> items;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final it in items)
          PNPressable(
            onTap: () => onChanged(it.value),
            scale: .92,
            semanticLabel: '${it.label} size',
            child: AnimatedContainer(
              duration: PNMotion.fast,
              curve: PNMotion.press,
              width: 52,
              height: 40,
              decoration: BoxDecoration(
                color: it.value == value
                    ? (c.isDark ? Colors.white.withValues(alpha: .18) : c.link.withValues(alpha: .12))
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(PNRadius.sm),
              ),
              child: Center(
                child: PNIcon(
                  it.icon,
                  size: 24,
                  color: it.value == value ? (c.isDark ? Colors.white : c.link) : c.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// [PNTabTrack] for more tabs than fit: the same dark glass track with the
/// selected tab on a primary-gradient thumb that slides between them, but
/// the tabs keep their own widths and the track scrolls sideways inside
/// itself. Choosing a tab slides the thumb and brings it into view by
/// animating the track's own controller, never [Scrollable.ensureVisible]
/// (which would also scroll the page around it).
class PNScrollTabTrack<T> extends StatefulWidget {
  const PNScrollTabTrack({
    super.key,
    required this.items,
    required this.value,
    required this.onChanged,
    this.padding = EdgeInsets.zero,
  });

  final List<({T value, String label})> items;
  final T value;
  final ValueChanged<T> onChanged;

  /// Space around the track (the page's edge).
  final EdgeInsets padding;

  @override
  State<PNScrollTabTrack<T>> createState() => _PNScrollTabTrackState<T>();
}

class _PNScrollTabTrackState<T> extends State<PNScrollTabTrack<T>> {
  final _scroll = ScrollController();
  final _view = GlobalKey();
  final _row = GlobalKey();
  late List<GlobalKey> _keys = [for (final _ in widget.items) GlobalKey()];

  /// The thumb: the selected tab's left edge and width in the row, once laid out.
  ({double left, double width})? _thumb;

  /// More tabs past the track's edge: that edge fades, so the next tab peeks
  /// out and the track reads as scrollable.
  bool _moreLeft = false;
  bool _moreRight = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_edges);
    WidgetsBinding.instance.addPostFrameCallback((_) => _settle(animate: false));
  }

  void _edges() {
    if (!mounted || !_scroll.hasClients || !_scroll.position.hasContentDimensions) return;
    final p = _scroll.position;
    final left = p.pixels > p.minScrollExtent + 1;
    final right = p.pixels < p.maxScrollExtent - 1;
    if (left != _moreLeft || right != _moreRight) {
      setState(() {
        _moreLeft = left;
        _moreRight = right;
      });
    }
  }

  @override
  void didUpdateWidget(PNScrollTabTrack<T> old) {
    super.didUpdateWidget(old);
    if (old.items.length != widget.items.length) _keys = [for (final _ in widget.items) GlobalKey()];
    WidgetsBinding.instance.addPostFrameCallback((_) => _settle(animate: old.value != widget.value));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  RenderBox? _box(GlobalKey k) {
    final b = k.currentContext?.findRenderObject() as RenderBox?;
    return b != null && b.attached && b.hasSize ? b : null;
  }

  /// Measures the selected tab for the thumb, then centres it in the track,
  /// as far as the track can scroll.
  void _settle({bool animate = true}) {
    if (!mounted) return;
    final i = widget.items.indexWhere((t) => t.value == widget.value);
    final tab = i < 0 ? null : _box(_keys[i]);
    final row = _box(_row);
    final view = _box(_view);
    if (tab == null || row == null || view == null) return;
    final left = tab.localToGlobal(Offset.zero, ancestor: row).dx;
    final thumb = (left: left, width: tab.size.width);
    if (thumb != _thumb) setState(() => _thumb = thumb);
    _edges();
    if (!_scroll.hasClients) return;
    final p = _scroll.position;
    final x = tab.localToGlobal(Offset.zero, ancestor: view).dx;
    final target = (p.pixels + x - (view.size.width - tab.size.width) / 2).clamp(p.minScrollExtent, p.maxScrollExtent);
    if ((target - p.pixels).abs() < .5) return;
    if (animate) {
      _scroll.animateTo(target, duration: PNMotion.base, curve: PNMotion.press);
    } else {
      _scroll.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final selected = widget.items.indexWhere((t) => t.value == widget.value);
    // As tall as PNTabTrack, and taller for larger text.
    final height = (MediaQuery.textScalerOf(context).scale(13) * 1.4 + 26).clamp(44.0, 96.0);
    final thumb = _thumb;
    return Padding(
      padding: widget.padding,
      child: Container(
        height: height,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: Colors.black.withValues(alpha: .18),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        child: ClipRRect(
          key: _view,
          borderRadius: BorderRadius.circular(18),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => LinearGradient(
              stops: const [0, .12, .8, 1],
              // Eased, not cut: the next tab stays faintly there.
              colors: [
                _moreLeft ? Colors.white.withValues(alpha: .25) : Colors.white,
                Colors.white,
                Colors.white,
                _moreRight ? Colors.white.withValues(alpha: .25) : Colors.white,
              ],
            ).createShader(r),
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              child: Stack(
                children: [
                  if (thumb != null)
                    AnimatedPositioned(
                      duration: PNMotion.base,
                      curve: PNMotion.press,
                      left: thumb.left,
                      width: thumb.width,
                      top: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: c.primaryGradient,
                          boxShadow: c.primaryShadow,
                        ),
                      ),
                    ),
                  Row(
                    key: _row,
                    children: [
                      for (final (i, item) in widget.items.indexed)
                        PNPressable(
                          key: _keys[i],
                          onTap: () {
                            if (i != selected) HapticFeedback.selectionClick();
                            widget.onChanged(item.value);
                          },
                          scale: .97,
                          semanticLabel: [item.label, if (i == selected) 'selected'].join(', '),
                          child: Container(
                            height: height - 8,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            // Until the thumb is measured, the tab draws its own.
                            decoration: thumb == null && i == selected
                                ? BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: c.primaryGradient)
                                : null,
                            child: Text(
                              item.label,
                              maxLines: 1,
                              style: PNTypography.caption1Semi.copyWith(
                                color: i == selected ? c.primaryInk : c.textSecondary,
                                fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
