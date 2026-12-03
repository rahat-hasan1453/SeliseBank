part of 'frost_nav.dart';

/// Home's full-page search. Tapping the header's search bar moves the bar down
/// to sit on the keyboard. Filters, suggestions and results fill the page above
/// it, starting from the top. It searches the same index as the nav's services
/// search ([_find]).
class FrostSearchPage extends StatefulWidget {
  const FrostSearchPage._({required this.from, required this.route, required this.onTap, required this.onService});

  /// The header's search bar in screen coordinates. The bar flies from here, and back on close.
  final Rect from;
  final Animation<double> route;

  /// A key, person or bill: what Home's own taps open.
  final ValueChanged<String> onTap;

  /// A service: Home opens the nav panel on it.
  final ValueChanged<String> onService;

  static Future<void> open(
    BuildContext context, {
    required Rect from,
    required ValueChanged<String> onTap,
    required ValueChanged<String> onService,
  }) {
    // Like Home's hero: the app's MediaQuery turns animations off whenever decorative motion is off, but
    // this move is how the page opens, so only the system's Reduce Motion or the app's Off skip it.
    final still =
        View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ||
        PNMotion.level == MotionLevel.off;
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: still ? Duration.zero : const Duration(milliseconds: 500), // about the iOS keyboard's rise
        reverseTransitionDuration: still ? Duration.zero : const Duration(milliseconds: 240),
        pageBuilder: (context, a, _) => FrostSearchPage._(from: from, route: a, onTap: onTap, onService: onService),
      ),
    );
  }

  @override
  State<FrostSearchPage> createState() => _FrostSearchPageState();
}

/// Recent searches. shortcut: kept in memory only, so they reset on restart; store them once search history is real.
/// The tallest keyboard seen, for aiming the bar on the next open.
double _kbSeen = 0;

final _recent = <String>['Sonia Khan', 'Electricity', 'Own Accounts'];

class _FrostSearchPageState extends State<FrostSearchPage> {
  final _q = TextEditingController();
  final _focus = FocusNode();
  _Kind? _filter;

  late final _t = CurvedAnimation(parent: widget.route, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);

  /// The page's content fades in once the bar is on its way.
  late final _fade = CurvedAnimation(
    parent: widget.route,
    curve: const Interval(.3, 1, curve: Curves.easeOut),
  );

  static const _barH = 50.0;

  /// Where the bar last stood, held while the page fades out.
  Rect? _held;
  static const _soft = Color(0x8CFFFFFF);
  static const _line = Color(0x14FFFFFF);

  @override
  void initState() {
    super.initState();
    // Focus on the first frame, then ask for the keyboard again once the bar has landed: a focus made
    // while the page is still being pushed can leave iOS without its keyboard on the first tap.
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _focus.requestFocus() : null);
    widget.route.addStatusListener(_landed);
  }

  void _landed(AnimationStatus s) {
    if (s != AnimationStatus.completed || !mounted) return;
    _focus.hasFocus ? SystemChannels.textInput.invokeMethod<void>('TextInput.show') : _focus.requestFocus();
  }

  @override
  void dispose() {
    widget.route.removeStatusListener(_landed);
    _t.dispose();
    _fade.dispose();
    _q.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _close() {
    _focus.unfocus();
    Navigator.of(context).pop();
  }

  void _pick(_Hit r) {
    if (r.si >= _ok) {
      showPNToast(context, '${_svcs[r.si].name} is coming soon');
      return;
    }
    _recent
      ..remove(r.label)
      ..insert(0, r.label);
    if (_recent.length > 5) _recent.removeLast();
    _close();
    final act = r.act;
    act == null ? widget.onService(_svcs[r.si].name) : widget.onTap(_mapAct(act));
  }

  void _setQuery(String text) {
    _q.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
    _focus.requestFocus();
  }

  /// The results for [q], or with no words, everything of the chosen kind.
  List<_Hit> _hits(String q) => [
    for (final h in q.isEmpty ? _index : _find(q, limit: 99))
      if (_filter == null || h.kind == _filter) h,
  ];

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // The bar sits 12pt above the keyboard, or above the home indicator when the keyboard is down.
    final kb = mq.viewInsets.bottom;
    if (kb > _kbSeen) _kbSeen = kb;
    final bottom = math.max(kb, mq.padding.bottom) + 12;
    // Opening, the bar aims for where the keyboard will stop, so the two meet there instead of the
    // bar diving to the bottom and riding back up. shortcut: the first open guesses the keyboard's
    // height, and with a hardware keyboard (none shows) the bar drops from the guess when it lands.
    final aimKb = widget.route.status == AnimationStatus.forward
        ? math.max(kb, _kbSeen > 0 ? _kbSeen : mq.size.height * .385)
        : kb;
    final aim = math.max(aimKb, mq.padding.bottom) + 12;
    final to = Rect.fromLTWH(16, mq.size.height - aim - _barH, mq.size.width - 32, _barH);
    // Never under the keyboard, whatever the guess.
    final lowest = mq.size.height - bottom - _barH;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Home, blurred and darkened behind the page.
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _t,
              builder: (context, child) => BackdropFilter(
                // Heavy enough that Home's cards and text don't compete with the results.
                filter: ImageFilter.blur(sigmaX: 40 * _t.value, sigmaY: 40 * _t.value),
                child: ColoredBox(color: PNFrost.canvas.withValues(alpha: .86 * _t.value)),
              ),
            ),
          ),
          Positioned.fill(
            child: FadeTransition(
              opacity: _fade,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -.015), end: Offset.zero).animate(_fade),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: mq.padding.top + 8),
                    _top(),
                    Expanded(child: _body(bottom + _barH + 12)),
                  ],
                ),
              ),
            ),
          ),
          // Closing doesn't fly back: the bar stays where it was and fades out with the page.
          AnimatedBuilder(
            animation: _t,
            builder: (context, child) {
              final closing = widget.route.status == AnimationStatus.reverse;
              final rect = closing && _held != null
                  ? _held!
                  : _held = _clampTop(Rect.lerp(widget.from, to, _t.value)!, lowest);
              return Positioned.fromRect(
                rect: rect,
                child: closing ? Opacity(opacity: _t.value, child: child) : child!,
              );
            },
            child: _bar(),
          ),
        ],
      ),
    );
  }

  Rect _clampTop(Rect r, double lowest) => r.top > lowest ? r.shift(Offset(0, lowest - r.top)) : r;

  /// The filter chips, and Close on the right.
  Widget _top() {
    Widget chip(String label, _Kind? kind) {
      final on = _filter == kind;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: PNPressable(
          onTap: () => setState(() => _filter = kind),
          semanticLabel: label,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? Colors.white : const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: on ? Colors.white : const Color(0x24FFFFFF)),
            ),
            child: Text(
              label,
              style: PNFrost.style(14, FontWeight.w600, color: on ? PNFrost.canvas : PNFrost.textSoft),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(left: 16),
              children: [
                chip('All', null),
                chip('Services', _Kind.service),
                chip('People', _Kind.person),
                chip('Bills', _Kind.bill),
              ],
            ),
          ),
          PNPressable(
            onTap: _close,
            semanticLabel: 'Close search',
            child: const SizedBox.square(dimension: 44, child: Center(child: _Ti('x', size: 22))),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  Widget _body(double bottomPad) {
    final q = _q.text.trim().toLowerCase();
    final pad = EdgeInsets.fromLTRB(16, 12, 16, bottomPad);
    if (q.isEmpty && _filter == null) {
      final suggested = [
        for (final h in _index)
          if (h.act == null && h.si < _ok) h,
      ];
      return ListView(
        padding: pad,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (_recent.isNotEmpty) ...[
            _heading('Recent'),
            for (final r in _recent) _recentRow(r),
            const SizedBox(height: 20),
          ],
          _heading('Suggested'),
          for (final h in suggested) _row(h, ''),
        ],
      );
    }
    final hits = _hits(q);
    if (hits.isEmpty) {
      return Padding(
        padding: pad,
        child: Text(
          'No match for “${_q.text.trim()}”. Try another word.',
          style: PNFrost.style(14, FontWeight.w400, color: _soft),
        ),
      );
    }
    return ListView(
      padding: pad,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [for (final h in hits) _row(h, q)],
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: PNFrost.style(13, FontWeight.w600, color: _soft)),
  );

  /// A recent search: the grey row on top (fills the bar with it).
  Widget _recentRow(String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: PNPressable(
      onTap: () => _setQuery(text),
      semanticLabel: 'Search $text',
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: const Color(0x0FFFFFFF), borderRadius: BorderRadius.circular(14)),
        child: Row(
          children: [
            const _Ti('history', size: 20, color: _soft),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNFrost.style(15, FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _row(_Hit r, String q) {
    final dis = r.si >= _ok;
    final asset = r.asset;
    return PNPressable(
      onTap: () => _pick(r),
      semanticLabel: r.label,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: _line)),
        ),
        child: Row(
          children: [
            if (asset != null)
              ClipOval(child: Image.asset(asset, width: 40, height: 40, fit: BoxFit.cover))
            else
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0x12FFFFFF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _line),
                ),
                child: _glow(r.si, 22),
              ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(_highlight(r.label, q, dis), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text(
                    dis ? 'Coming soon' : r.sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNFrost.style(12.5, FontWeight.w400, color: const Color(0x73FFFFFF)),
                  ),
                ],
              ),
            ),
            _Ti(dis ? 'lock' : 'arrow-up-right', size: 16, color: const Color(0x66FFFFFF)),
          ],
        ),
      ),
    );
  }

  /// The words typed, in bold white inside the label.
  TextSpan _highlight(String label, String q, bool dis) {
    final base = PNFrost.style(16, FontWeight.w500, color: dis ? const Color(0x66FFFFFF) : PNFrost.textSoft);
    final i = q.isEmpty ? -1 : label.toLowerCase().indexOf(q);
    if (i < 0) return TextSpan(text: label, style: base);
    return TextSpan(
      children: [
        TextSpan(text: label.substring(0, i), style: base),
        TextSpan(
          text: label.substring(i, i + q.length),
          style: base.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        TextSpan(text: label.substring(i + q.length), style: base),
      ],
    );
  }

  /// The bar: it starts as the header's search bar and ends on the keyboard with a send button.
  Widget _bar() => AnimatedBuilder(
    animation: _t,
    builder: (context, child) {
      final t = _t.value;
      return LayoutBuilder(
        builder: (context, box) {
          final r = box.maxHeight / 2;
          return CustomPaint(
            foregroundPainter: FrostPillRim(radius: r),
            child: DecoratedBox(
              decoration: BoxDecoration(
                // The header's white 12%, turning solid on the keyboard so the list can't show through.
                color: Color.lerp(const Color(0x1FFFFFFF), const Color(0xFF2A3042), t),
                borderRadius: BorderRadius.circular(r),
                // White 30% edge, softer by request; just under WCAG 1.4.11's 3:1 against the page.
                border: Border.all(color: Color.lerp(const Color(0x00FFFFFF), const Color(0x4DFFFFFF), t)!, width: 1.5),
              ),
              child: Padding(
                padding: EdgeInsets.only(left: 14, right: 4 + 4 * t),
                child: Row(
                  children: [
                    SvgPicture.asset(
                      'assets/home_frost/iconsax/search-normal.svg',
                      width: 20,
                      height: 20,
                      colorFilter: const ColorFilter.mode(PNFrost.textSoft, BlendMode.srcIn),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: child!),
                    Opacity(
                      opacity: t,
                      child: PNPressable(
                        onTap: _submit,
                        semanticLabel: 'Search',
                        child: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          // A deeper blue than the brand's #2F9BFF so the white arrow passes 3:1.
                          decoration: const BoxDecoration(color: Color(0xFF1A73E8), shape: BoxShape.circle),
                          child: const Icon(Icons.arrow_upward_rounded, size: 20, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
    child: TextField(
      controller: _q,
      focusNode: _focus,
      cursorColor: const Color(0xFF2F9BFF),
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _submit(),
      style: PNFrost.style(15, FontWeight.w400),
      decoration: InputDecoration.collapsed(
        hintText: 'Search',
        hintStyle: PNFrost.style(14, FontWeight.w400, color: PNFrost.textSoft),
      ),
    ),
  );

  /// Return or the send button: opens the top result.
  void _submit() {
    final hits = _hits(_q.text.trim().toLowerCase());
    if (_q.text.trim().isEmpty || hits.isEmpty) return _focus.requestFocus();
    _pick(hits.first);
  }
}
