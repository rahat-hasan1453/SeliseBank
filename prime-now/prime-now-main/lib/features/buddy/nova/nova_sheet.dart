import 'dart:async';
import 'dart:collection';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../upgrade/upgrade_screen.dart' show pickProof;
import '../buddy_data.dart';
import '../buddy_screen.dart' show BuddyFlowOpener;
import 'nova_orb.dart';

/// The assistant over Home: a sheet rises from the bottom with the orb
/// floating above it. Same chats and script as NOW Buddy ([BuddyController]).
Future<void> openNovaSheet(BuildContext context, {required BuddyController controller, required BuddyFlowOpener openFlow}) =>
    Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: const Color(0x9E02040E),
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (_, a, _) => NovaSheet(controller: controller, openFlow: openFlow, route: a),
      ),
    );

const _sheet = Color(0xFF121318);
const _raised = Color(0xFF1C1E26);
const _btn = Color(0xFF2B2D35);
const _botBubble = Color(0xFF1F1F20);
const _blue = Color(0xFF9DB8FF);
const _ink = Color(0xFF0A1440);
const _soft = Color(0xFFA7ADC2);
const _hint = Color(0xFF7D8399);
const _line = Color(0x24FFFFFF);
const _personRing = Color(0xFF4FD1A1);
const _personFill = Color(0xFF2B3550);
const _personInk = Color(0xFFCFE0FF);

TextStyle _t(double size, [FontWeight w = FontWeight.w500, Color color = PNFrost.text, double? height]) =>
    PNFrost.style(size, w, color: color, height: height);

class NovaSheet extends StatefulWidget {
  const NovaSheet({super.key, required this.controller, required this.openFlow, required this.route});
  final BuddyController controller;
  final BuddyFlowOpener openFlow;

  /// The route's animation: the sheet slides up, the orb drops in.
  final Animation<double> route;

  @override
  State<NovaSheet> createState() => _NovaSheetState();
}

class _NovaSheetState extends State<NovaSheet> with SingleTickerProviderStateMixin {
  BuddyController get _c => widget.controller;
  final _text = TextEditingController();
  final _focus = FocusNode();

  /// The welcome's entrance: pieces fade and rise in one after another
  /// (a staggered timeline, like a GSAP reveal).
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1150));
  Timer? _introDelay;
  bool _wasWelcome = true;

  /// One piece's slice of the intro, eased.
  Animation<double> _at(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(parent: _intro, curve: Interval(from, to, curve: curve));

  void _playIntro({Duration delay = Duration.zero}) {
    _introDelay?.cancel();
    final still = View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ||
        PNMotion.level == MotionLevel.off;
    if (still) {
      _intro.value = 1;
      return;
    }
    _intro.value = 0;
    _introDelay = Timer(delay, () {
      if (mounted) _intro.forward();
    });
  }
  final _scroll = ScrollController();
  ({String name, String detail})? _file;
  bool _flowOpen = false;
  int _shown = 0;

  /// Messages already on screen (they don't write themselves again), and
  /// the chat they belong to.
  final _old = HashSet<BuddyItem>.identity();
  Object? _oldChat = const Object();

  /// A short mood after something lands (a reply, a finished flow).
  NovaMood? _flash;
  Timer? _flashTimer;
  Object? _lastItem;

  /// Nova's happy nod before it steps aside for the person.
  bool _nodding = false;
  @override
  void initState() {
    super.initState();
    _c.onPersonRequested = _talkToPerson;
    _c.addListener(_changed);
    _text.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
    // Starts while the sheet is still rising.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _playIntro(delay: const Duration(milliseconds: 220));
    });
  }

  @override
  void dispose() {
    if (_c.onPersonRequested == _talkToPerson) _c.onPersonRequested = null;
    _c.removeListener(_changed);
    _flashTimer?.cancel();
    _text.dispose();
    _focus.dispose();
    _introDelay?.cancel();
    _intro.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    final welcome = _c.current == null;
    if (welcome && !_wasWelcome) _playIntro();
    _wasWelcome = welcome;
    final last = _c.current?.items.lastOrNull;
    if (last != null && !identical(last, _lastItem)) {
      _lastItem = last;
      switch (last) {
        case BuddyBot() || BuddyAgent() || BuddyCardItem() || BuddyQuick():
          _setFlash(NovaMood.typing, 700);
        case BuddyNote():
          _setFlash(NovaMood.success, 1800);
        case BuddyEnd():
          _setFlash(NovaMood.sad, 1600);
        default:
      }
    }
    if (mounted) setState(() {});
  }

  void _setFlash(NovaMood m, int ms) {
    _flashTimer?.cancel();
    _flash = m;
    _flashTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted) {
        setState(() {
          _flash = null;
          _nodding = false;
        });
      }
    });
  }

  /// A person has (or is about to have) the chat: Nova sleeps in the header.
  bool _person(BuddyChat? chat) => chat != null && chat.agent != AgentState.none && !_nodding;

  NovaMood get _mood {
    if (_person(_c.current)) return NovaMood.asleep;
    if (_flash case final m?) return m;
    if (_c.typing) return NovaMood.thinking;
    if (_text.text.trim().isNotEmpty) return NovaMood.active;
    return NovaMood.idle;
  }

  // ── Actions ──

  void _close() => Navigator.of(context).maybePop();

  void _send() {
    final t = _text.text.trim();
    final f = _file;
    if (t.isEmpty && f == null) return;
    HapticFeedback.selectionClick();
    _c.send(t, file: f == null ? null : BuddyFile(f.name, f.detail));
    _text.clear();
    setState(() => _file = null);
  }

  Future<void> _attach() async {
    final f = await pickProof(context, photoName: 'Photo');
    if (f == null || !mounted) return;
    setState(() => _file = (name: f.name, detail: f.detail));
  }

  Future<void> _openFlow(BuddyCard card) async {
    if (_flowOpen) return;
    _flowOpen = true;
    try {
      final r = await widget.openFlow(context, card);
      if (mounted) _c.flowReturned(r);
    } finally {
      _flowOpen = false;
    }
  }

  void _talkToPerson() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    if (_c.goToPersonChat()) return;
    _personSheet();
  }

  Future<void> _personSheet() async {
    final pick = await _showSheet<String>(_PersonSheet(online: _c.online));
    if (!mounted) return;
    switch (pick) {
      case 'connect':
        // Nova nods once, then steps aside for the person.
        _nodding = true;
        _setFlash(NovaMood.happy, 900);
        _c.connect();
      case 'call':
        // TODO(nova): open the dialler once a launcher is added.
        showPNToast(context, 'Opens the phone to call ${Brand.hotline}');
      case 'message':
        _c.leaveMessage();
    }
  }

  Future<void> _pastChats() async {
    final pick = await _showSheet<BuddyChat>(_ChatsSheet(controller: _c), tall: true);
    if (pick != null && mounted) _c.openChat(pick, readOnly: pick.finished);
  }

  Future<T?> _showSheet<T>(Widget child, {bool tall = false}) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x9E02040E),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * (tall ? .82 : .7)),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF1A1B21),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: Color(0x1AFFFFFF))),
        ),
        padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.paddingOf(ctx).bottom + 16),
        child: child,
      ),
    ),
  );

  /// Keeps a reply that is writing itself in view.
  void _followBottom() {
    if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(_scroll.position.maxScrollExtent, duration: PNMotion.base, curve: Curves.easeOutCubic);
  });

  // ── Building ──

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final width = MediaQuery.sizeOf(context).width;
    // The orb hovers on the sheet's top edge; its name pill sits under it.
    const orb = 64.0, mini = 40.0, above = 40.0;
    final sheetTop = top + 8 + above + 24;
    final orbTop = sheetTop - above;
    final chat = _c.current;
    final person = _person(chat);
    if (!identical(chat, _oldChat)) {
      _oldChat = chat;
      _old.addAll(chat?.items ?? const []);
    }
    final count = (chat?.items.length ?? 0) + (_c.typing || (chat?.agentTyping ?? false) ? 1 : 0);
    if (count != _shown) {
      _shown = count;
      _toBottom();
    }
    final a = CurvedAnimation(parent: widget.route, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _c.close();
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // Tapping the dimmed Home above the sheet closes it.
            Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _close)),
            Positioned(
              top: sheetTop,
              left: 0,
              right: 0,
              bottom: 0,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(a),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: _sheet,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border(top: BorderSide(color: Color(0x14FFFFFF))),
                  ),
                  child: Stack(
                    children: [
                      const Positioned(top: 0, left: 0, right: 0, height: 260, child: _Tint()),
                      Column(
                        children: [
                          _header(chat, person),
                          Expanded(child: chat == null ? _welcome() : _chat(chat)),
                          if (_showChips(chat)) _chips(chat),
                          _Reveal(anim: _at(.7, 1), dy: 18, child: _footer(chat)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // The orb flies here from the nav's chat button (and back on close).
            // With a person it shrinks into the header's left corner, asleep.
            AnimatedPositioned(
              duration: const Duration(milliseconds: 560),
              curve: Curves.easeInOutCubic,
              top: person ? sheetTop + 14 : orbTop,
              left: person ? 14 : (width - orb) / 2,
              width: person ? mini : orb,
              height: person ? mini : orb,
              child: Semantics(
                button: person,
                label: person ? 'Back to ${Brand.assistant}' : null,
                child: GestureDetector(
                  onTap: person ? _c.startNew : null,
                  child: FittedBox(
                    child: Hero(
                      tag: kNovaHeroTag,
                      createRectTween: novaRectTween,
                      // While you type, Nova looks down at the text field.
                      child: NovaOrb(mood: _mood, size: orb, gaze: _focus.hasFocus && !person ? const Offset(0, 10) : null),
                    ),
                  ),
                ),
              ),
            ),
            // The person's avatar takes the top spot while they have the chat,
            // drawn over the sheet's edge like the orb.
            Positioned(
              top: orbTop,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                child: AnimatedOpacity(
                  opacity: person ? 1 : 0,
                  duration: PNMotion.base,
                  child: AnimatedScale(
                    scale: person ? 1 : .6,
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutBack,
                    child: _Float(
                      child: _PersonAvatar(
                        initials: _initials(_c.agentName),
                        waiting: chat?.agent == AgentState.waiting,
                        size: orb,
                      ),
                    ),
                  ),
                ),
              ),
              ),
            ),
            // Who is talking, under the orb (or the person's avatar).
            Positioned(
              top: orbTop + orb + 6,
              left: 0,
              right: 0,
              child: FadeTransition(
                opacity: a,
                child: Center(
                  child: _Reveal(
                    anim: _at(0, .32, Curves.easeOutBack),
                    scaleFrom: .6,
                    dy: -6,
                    child: _NamePill(label: _pillLabel(chat, person), busy: _pillBusy(chat, person)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Nova, Thinking, Connecting…, or the person's name.
  String _pillLabel(BuddyChat? chat, bool person) {
    if (!person) return _c.typing ? 'Thinking' : Brand.assistant;
    return switch (chat!.agent) {
      AgentState.waiting => 'Connecting…',
      AgentState.live => '${_c.agentName} · Support',
      _ => _c.agentName,
    };
  }

  bool _pillBusy(BuddyChat? chat, bool person) =>
      person ? chat!.agent == AgentState.waiting : _c.typing;

  Widget _header(BuddyChat? chat, bool person) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
    child: Row(
      children: [
        // With a person, the sleeping orb sits here (drawn over the sheet).
        // On the welcome, History sits beside Talk to a person instead.
        if (person || chat == null)
          const SizedBox(width: 40, height: 40)
        else
          _RoundButton(label: 'Past chats', onTap: _pastChats, child: const _MenuGlyph()),
        const Spacer(),
        _RoundButton(
          label: 'Close',
          onTap: _close,
          child: const PNIcon(PNGlyph.close, size: 18, color: PNFrost.text),
        ),
      ],
    ),
  );

  static String _initials(String name) =>
      name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.isEmpty ? '' : w[0].toUpperCase()).join();

  Widget _welcome() {
    final unread = _c.open.any((c) => c.unread);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Nova's greeting comes out under the orb, in a glass bubble.
          Center(
            child: _Reveal(
              anim: _at(.12, .5, Curves.easeOutBack),
              scaleFrom: .82,
              dy: -10,
              alignment: Alignment.topCenter,
              child: _GlassBubble(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Hi ${_c.firstName},\n'),
                    TextSpan(text: 'how can I help?', style: _t(18, FontWeight.w600, _blue, 1.3)),
                  ],
                ),
                textAlign: TextAlign.center,
                style: _t(18, FontWeight.w600, PNFrost.text, 1.3),
              ),
            ),
            ),
          ),
          const SizedBox(height: 28),
          _Reveal(
            anim: _at(.34, .64),
            child: Text(
              'Ask about your account, payments or the app. I’ll take you to the right place.',
              textAlign: TextAlign.center,
              style: _t(14, FontWeight.w400, _soft, 1.45),
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Reveal(
                    anim: _at(.44, .76),
                    dy: 18,
                    child: _Row(
                      glyph: PNGlyph.user,
                      title: 'Talk to a person',
                      line: _c.online ? 'Usually replies in a few minutes' : 'Back at 9 AM · or call ${Brand.hotline}',
                      onTap: _talkToPerson,
                      boxed: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _Reveal(
                  anim: _at(.52, .84),
                  dy: 18,
                  child: _HistoryButton(onTap: _pastChats, dot: unread),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _showChips(BuddyChat? chat) => chat == null || !(chat.withPerson || chat.finished || _c.readOnly);

  Widget _chips(BuddyChat? chat) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
      children: [
        // The welcome already has Talk to a person, so it offers quick asks.
        if (chat == null) ...[
          _Reveal(
            anim: _at(.6, .86),
            dy: 12,
            child: _Chip(label: 'Pay a bill', onTap: () => _c.send('Pay a bill', key: 'bill')),
          ),
          const SizedBox(width: 8),
          _Reveal(
            anim: _at(.66, .92),
            dy: 12,
            child: _Chip(label: 'Block my card', onTap: () => _c.send('Block my card', key: 'block')),
          ),
          const SizedBox(width: 8),
        ],
        _Reveal(
          anim: _at(.72, .98),
          dy: 12,
          child: _Chip(glyph: PNGlyph.messageSquare, label: 'Raise a complaint', onTap: () => _c.send('Raise a complaint')),
        ),
        if (chat != null) ...[
          const SizedBox(width: 8),
          _Chip(glyph: PNGlyph.user, label: 'Talk to a person', onTap: _talkToPerson),
        ],
      ],
    ),
  );

  // Older messages fade out as they slide up under the name pill.
  Widget _chat(BuddyChat chat) => ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (r) => const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x00000000), Color(0xFF000000)],
      stops: [0, 1],
    ).createShader(Rect.fromLTWH(0, 0, r.width, 28)),
    child: ListView(
    controller: _scroll,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(14, 24, 14, 16),
    children: [
      for (final item in chat.items)
        Padding(
          key: ObjectKey(item),
          padding: const EdgeInsets.only(bottom: 10),
          child: _FadeUp(child: _item(item)),
        ),
      if (chat.agentTyping) _Bubble(text: '', avatar: _initials(_c.agentName), dots: true),
      if (_c.typing && identical(chat, _c.current)) _Steps(steps: _c.steps),
    ],
  ),
  );

  Widget _item(BuddyItem item) {
    final live = !_c.readOnly;
    return switch (item) {
      BuddyMine(:final text) => _Bubble(text: text, mine: true),
      BuddyFile(:final name, :final detail) => _Bubble(text: name, caption: detail, mine: true, file: true),
      // Nova talks in plain text (no bubble); a new reply writes itself.
      BuddyBot(:final text) => _Said(text: text, write: !_old.contains(item), onGrow: _followBottom),
      BuddyAgent(:final text) => _Bubble(
        text: text,
        caption: '${_c.agentName} · ${Brand.bank}',
        avatar: _initials(_c.agentName),
      ),
      BuddyQuick(:final options) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (label, key) in options)
            _Chip(label: label, onTap: live ? () => _c.send(label, key: key) : null),
        ],
      ),
      BuddyCardItem(:final card) => _Row(
        glyph: card.glyph,
        title: card.title,
        line: card.line,
        onTap: live ? () => _openFlow(card) : null,
        boxed: true,
      ),
      BuddyNote(:final text, :final link) => Row(
        children: [
          const PNIcon(PNGlyph.checkCircle, size: 16, color: _blue),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: _t(13, FontWeight.w400, _soft, 1.4))),
          if (link != null)
            PNPressable(
              onTap: link.onTap,
              semanticLabel: link.label,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(link.label, style: _t(13, FontWeight.w600, _blue)),
              ),
            ),
        ],
      ),
      BuddyEvent(:final text) => Text(text, textAlign: TextAlign.center, style: _t(12, FontWeight.w400, _soft)),
      BuddyWaiting(:final place, :final minutes) => _Waiting(place: place, minutes: minutes),
      BuddyEnd() => Column(
        children: [
          Text('${_c.agentName} closed this chat.', style: _t(13, FontWeight.w400, _soft)),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Chip(label: 'Reopen', onTap: _c.reopen),
              const SizedBox(width: 8),
              _Chip(label: 'Back to ${Brand.assistant}', onTap: _c.startNew),
            ],
          ),
        ],
      ),
    };
  }

  Widget _footer(BuddyChat? chat) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final pad = EdgeInsets.fromLTRB(14, 4, 14, bottom + 10);
    if (chat != null && chat.closedByAgent) return SizedBox(height: bottom);
    if (chat != null && _c.readOnly) {
      return Padding(
        padding: pad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('This chat is finished.', textAlign: TextAlign.center, style: _t(13, FontWeight.w400, _soft)),
            const SizedBox(height: 10),
            _PrimaryButton(label: 'Start a new chat', onTap: _c.startNew),
          ],
        ),
      );
    }
    final canSend = _text.text.trim().isNotEmpty || _file != null;
    final hint = switch (chat?.agent) {
      AgentState.live => 'Message ${_c.agentName}',
      AgentState.waiting => 'Message support',
      _ => 'Ask ${Brand.assistant}',
    };
    return Padding(
      padding: pad,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: _raised,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0x1AFFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_file case final f?)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
                child: _Chip(
                  glyph: PNGlyph.paperclip,
                  label: f.name,
                  onTap: () => setState(() => _file = null),
                  trailing: PNGlyph.close,
                ),
              ),
            Row(
              children: [
                _RoundButton(
                  label: 'Attach a file',
                  size: 38,
                  onTap: _attach,
                  child: const PNIcon(PNGlyph.paperclip, size: 18, color: PNFrost.text),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const ValueKey('nova-field'),
                    controller: _text,
                    focusNode: _focus,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    cursorColor: _blue,
                    style: _t(15, FontWeight.w400),
                    decoration: InputDecoration.collapsed(hintText: hint, hintStyle: _t(15, FontWeight.w400, _hint)),
                  ),
                ),
                const SizedBox(width: 8),
                _RoundButton(
                  label: 'Send',
                  size: 38,
                  fill: canSend ? _blue : _btn,
                  onTap: canSend ? _send : null,
                  child: PNIcon(PNGlyph.arrowUp, size: 18, color: canSend ? _ink : PNFrost.text),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Pieces ──

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.label, required this.child, this.onTap, this.size = 40, this.fill = _btn});
  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final Color fill;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: AnimatedContainer(
      duration: PNMotion.base,
      width: size,
      height: size,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: child,
    ),
  );
}

/// Two lines, the lower one shorter (the reference's menu mark).
class _MenuGlyph extends StatelessWidget {
  const _MenuGlyph();

  @override
  Widget build(BuildContext context) {
    Widget bar(double w) => Container(
      width: w,
      height: 2.4,
      decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(2)),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [bar(16), const SizedBox(height: 5), bar(10)],
    );
  }
}

class _Caps extends StatelessWidget {
  const _Caps(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: PNFrost.style(11, FontWeight.w600, color: _hint, tracking: 1.5)),
  );
}

/// A row to tap: icon tile, title, line, chevron. [boxed]: its own card.
class _Row extends StatelessWidget {
  const _Row({required this.glyph, required this.title, required this.line, this.onTap, this.boxed = false});
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback? onTap;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: _btn, borderRadius: BorderRadius.circular(12)),
          alignment: Alignment.center,
          child: PNIcon(glyph, size: 18, color: PNFrost.text),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15, FontWeight.w600)),
              const SizedBox(height: 2),
              Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, FontWeight.w400, _soft)),
            ],
          ),
        ),
        const PNIcon(PNGlyph.chevronRight, size: 18, color: _hint),
      ],
    );
    return PNPressable(
      onTap: onTap,
      semanticLabel: title,
      scale: .98,
      child: Container(
        padding: boxed ? const EdgeInsets.symmetric(horizontal: 12, vertical: 11) : const EdgeInsets.symmetric(vertical: 10),
        decoration: boxed
            ? BoxDecoration(
                color: _raised,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0x14FFFFFF)),
              )
            : const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0x0FFFFFFF)))),
        child: row,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.onTap, this.glyph, this.trailing});
  final String label;
  final VoidCallback? onTap;
  final PNGlyph? glyph;
  final PNGlyph? trailing;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (glyph != null) ...[PNIcon(glyph!, size: 16, color: PNFrost.text), const SizedBox(width: 7)],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, FontWeight.w600)),
          ),
          if (trailing != null) ...[const SizedBox(width: 7), PNIcon(trailing!, size: 14, color: _soft)],
        ],
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    this.mine = false,
    this.caption,
    this.file = false,
    this.avatar,
    this.dots = false,
  });
  final String text;
  final bool mine;
  final String? caption;
  final bool file;

  /// A person's initials, drawn beside the bubble so it never reads as Nova.
  final String? avatar;

  /// The person is typing: three dots instead of text.
  final bool dots;

  @override
  Widget build(BuildContext context) {
    final bubble = _bubble(context);
    if (avatar == null) return bubble;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _PersonAvatar(initials: avatar!, size: 24),
        const SizedBox(width: 8),
        Expanded(child: bubble),
      ],
    );
  }

  Widget _bubble(BuildContext context) {
    final fg = mine ? _ink : PNFrost.text;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76),
        child: Column(
          crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (caption != null && !file)
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 4),
                child: Text(caption!, style: _t(11, FontWeight.w500, _soft)),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: mine ? _blue : _botBubble,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(mine ? 18 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 18),
                ),
              ),
              child: file
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PNIcon(PNGlyph.paperclip, size: 16, color: fg),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(text, style: _t(14, FontWeight.w600, fg)),
                              Text(caption ?? '', style: _t(11, FontWeight.w400, fg.withValues(alpha: .7))),
                            ],
                          ),
                        ),
                      ],
                    )
                  : dots
                  ? const _Dots()
                  : Text(text, style: _t(15, FontWeight.w400, fg, 1.4)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A slow up-and-down bob, like the orb's float. Still with Reduce Motion
/// or Motion: Off.
class _Float extends StatefulWidget {
  const _Float({required this.child});
  final Widget child;

  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ||
        PNMotion.level == MotionLevel.off;
    if (still) {
      _a.stop();
    } else if (!_a.isAnimating) {
      _a.repeat(reverse: true);
    }
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (_, child) =>
          Transform.translate(offset: Offset(0, -2.5 + 5 * Curves.easeInOut.transform(_a.value)), child: child),
    );
  }
}

/// One piece of the intro: fades in while rising (or dropping) [dy] and
/// growing from [scaleFrom], as [anim] runs 0 → 1.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.anim,
    required this.child,
    this.dy = 14,
    this.scaleFrom = 1,
    this.alignment = Alignment.center,
  });
  final Animation<double> anim;
  final Widget child;
  final double dy;
  final double scaleFrom;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: anim,
    child: child,
    builder: (_, child) {
      final v = anim.value;
      return Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, dy * (1 - v)),
          child: Transform.scale(scale: scaleFrom + (1 - scaleFrom) * v, alignment: alignment, child: child),
        ),
      );
    },
  );
}

/// A soft blue-and-red light at the top of the sheet, echoing the orb's ring.
class _Tint extends StatelessWidget {
  const _Tint();

  @override
  Widget build(BuildContext context) {
    final (blue, red) = Brand.current.assistantRing;
    return IgnorePointer(
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-.8, -1.1),
                  radius: 1.1,
                  colors: [blue.withValues(alpha: .07), blue.withValues(alpha: 0)],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(.85, -1.1),
                  radius: 1.1,
                  colors: [red.withValues(alpha: .06), red.withValues(alpha: 0)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small pill under the orb: who is talking, with a spinner while busy.
class _NamePill extends StatelessWidget {
  const _NamePill({required this.label, this.busy = false});
  final String label;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: AnimatedSize(
      duration: PNMotion.base,
      curve: Curves.easeOutCubic,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 4, 10, 5),
        decoration: BoxDecoration(
          color: const Color(0xFF1D1F26),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0x1FFFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy) ...[
              const SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.5, color: _blue)),
              const SizedBox(width: 6),
            ],
            Text(label, style: _t(12, FontWeight.w600)),
          ],
        ),
      ),
    ),
  );
}

/// Glass speech bubble whose tail points up at the orb.
class _GlassBubble extends StatelessWidget {
  const _GlassBubble({required this.child});
  final Widget child;
  static const _tail = 9.0;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _BubbleClip(),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: CustomPaint(
        painter: _BubblePaint(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 16 + _tail, 22, 16),
          child: child,
        ),
      ),
    ),
  );
}

Path _bubblePath(Size s) {
  const t = _GlassBubble._tail, w = 11.0;
  final body = RRect.fromLTRBR(0, t, s.width, s.height, const Radius.circular(24));
  final c = s.width / 2;
  final tail = Path()
    ..moveTo(c - w, t + 2)
    ..quadraticBezierTo(c - 3, t - 1, c, 0)
    ..quadraticBezierTo(c + 3, t - 1, c + w, t + 2)
    ..close();
  // One outline, so the border runs round the tail with no line across it.
  return Path.combine(PathOperation.union, Path()..addRRect(body), tail);
}

class _BubbleClip extends CustomClipper<Path> {
  @override
  Path getClip(Size size) => _bubblePath(size);

  @override
  bool shouldReclip(_BubbleClip oldClipper) => false;
}

class _BubblePaint extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = _bubblePath(size);
    final rect = Offset.zero & size;
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x24FFFFFF), Color(0x0AFFFFFF)],
        ).createShader(rect),
    );
    // A sheen across the top, like light on glass.
    canvas.drawRRect(
      RRect.fromLTRBR(18, _GlassBubble._tail + 6, size.width * .55, _GlassBubble._tail + 13, const Radius.circular(6)),
      Paint()..color = const Color(0x14FFFFFF),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x66FFFFFF), Color(0x1FFFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_BubblePaint oldDelegate) => false;
}

/// History, beside Talk to a person: past and open chats.
class _HistoryButton extends StatelessWidget {
  const _HistoryButton({required this.onTap, this.dot = false});
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: dot ? 'History, new reply' : 'History',
    child: Container(
      width: 72,
      decoration: BoxDecoration(
        color: _raised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const PNIcon(PNGlyph.history, size: 20, color: PNFrost.text),
                const SizedBox(height: 4),
                Text('History', style: _t(11, FontWeight.w500, _soft)),
              ],
            ),
          ),
          if (dot)
            const Positioned(
              top: 10,
              right: 12,
              child: SizedBox.square(
                dimension: 7,
                child: DecoratedBox(decoration: BoxDecoration(color: _personRing, shape: BoxShape.circle)),
              ),
            ),
        ],
      ),
    ),
  );
}

/// What Nova is doing: steps tick in one after another; the current one
/// shimmers, finished ones get a check.
class _Steps extends StatefulWidget {
  const _Steps({required this.steps});
  final List<String> steps;

  @override
  State<_Steps> createState() => _StepsState();
}

class _StepsState extends State<_Steps> with SingleTickerProviderStateMixin {
  late final _shine = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  Timer? _next;
  int _n = 1;

  @override
  void initState() {
    super.initState();
    _next = Timer.periodic(const Duration(milliseconds: 350), (t) {
      if (_n >= widget.steps.length) return t.cancel();
      setState(() => _n++);
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _shine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.steps.take(_n).toList();
    return Semantics(
      liveRegion: true,
      label: '${Brand.assistant} is thinking',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, s) in shown.indexed)
              _FadeUp(
                key: ValueKey(s),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      PNIcon(i < shown.length - 1 ? PNGlyph.check : PNGlyph.search, size: 14, color: _hint),
                      const SizedBox(width: 8),
                      if (i < shown.length - 1)
                        Text(s, style: _t(13, FontWeight.w400, _hint))
                      else
                        AnimatedBuilder(
                          animation: _shine,
                          builder: (_, child) => ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (r) => LinearGradient(
                              colors: const [_hint, PNFrost.text, _hint],
                              stops: const [.3, .5, .7],
                              begin: Alignment(-3 + 4 * _shine.value, 0),
                              end: Alignment(-1 + 4 * _shine.value, 0),
                            ).createShader(r),
                            child: child,
                          ),
                          child: Text(s, style: _t(13, FontWeight.w500)),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Nova's words as plain text. A new reply writes itself a word at a time.
class _Said extends StatefulWidget {
  const _Said({required this.text, required this.write, this.onGrow});
  final String text;
  final bool write;
  final VoidCallback? onGrow;

  @override
  State<_Said> createState() => _SaidState();
}

class _SaidState extends State<_Said> {
  late final _words = widget.text.split(' ');
  late int _n = widget.write ? 0 : _words.length;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_n < _words.length) {
      _timer = Timer.periodic(const Duration(milliseconds: 40), (t) {
        if (!mounted || _n >= _words.length) return t.cancel();
        setState(() => _n++);
        WidgetsBinding.instance.addPostFrameCallback((_) => widget.onGrow?.call());
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 24),
    // Screen readers get the whole reply at once.
    child: Semantics(
      label: widget.text,
      child: ExcludeSemantics(
        child: Text(_words.take(_n).join(' '), style: _t(15, FontWeight.w400, const Color(0xFFE6E8EF), 1.5)),
      ),
    ),
  );
}

/// The person in the chat: initials in a round plate. Big at the top (with
/// a green ring, or a turning ring while connecting), small beside bubbles.
class _PersonAvatar extends StatelessWidget {
  const _PersonAvatar({required this.initials, required this.size, this.waiting = false});
  final String initials;
  final double size;
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final big = size > 40;
    final plate = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: waiting ? _raised : _personFill,
        border: big && !waiting ? Border.all(color: _personRing, width: 2.5) : null,
        boxShadow: big && !waiting
            ? [BoxShadow(color: _personRing.withValues(alpha: .35), blurRadius: 18, spreadRadius: -2)]
            : null,
      ),
      child: waiting
          ? PNIcon(PNGlyph.user, size: size * .36, color: _hint)
          : Text(initials, style: _t(size * .34, FontWeight.w600, _personInk)),
    );
    if (!big || !waiting) return ExcludeSemantics(child: plate);
    return Semantics(
      label: 'Connecting you to a person',
      child: SizedBox(
        width: size + 12,
        height: size + 12,
        child: Stack(
          alignment: Alignment.center,
          children: [
            plate,
            const Positioned.fill(child: CircularProgressIndicator(strokeWidth: 2, color: _blue)),
          ],
        ),
      ),
    );
  }
}

/// Three dots that light up in turn (the person is typing).
class _Dots extends StatefulWidget {
  const _Dots();

  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Typing',
    child: SizedBox(
      height: 21,
      child: AnimatedBuilder(
        animation: _a,
        builder: (_, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _soft.withValues(alpha: .3 + .7 * (((_a.value * 3 - i) % 3) < 1 ? 1 : 0)),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// "Connecting you to a person": three breathing dots and the line.
class _Waiting extends StatefulWidget {
  const _Waiting({required this.place, required this.minutes});
  final int place;
  final int minutes;

  @override
  State<_Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<_Waiting> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  static String _nth(int n) => switch (n) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => '${n}th',
  };

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _a,
            builder: (_, _) => Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _blue.withValues(alpha: .3 + .7 * (((_a.value * 3 - i) % 3) < 1 ? 1 : 0)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text('Connecting you to a person', style: _t(15, FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
            'You’re ${_nth(widget.place)} in line · about ${widget.minutes} min. You can leave; we’ll let you know when they reply.',
            textAlign: TextAlign.center,
            style: _t(12, FontWeight.w400, _soft, 1.45),
          ),
        ],
      ),
    ),
  );
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap, this.outline = false});
  final String label;
  final VoidCallback onTap;
  final bool outline;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: outline ? null : _blue,
        borderRadius: BorderRadius.circular(25),
        border: outline ? Border.all(color: _line) : null,
      ),
      child: Text(label, style: _t(15, FontWeight.w600, outline ? PNFrost.text : _ink)),
    ),
  );
}

/// Talk to a person: what happens, then Connect me (or, after hours, leave
/// a message / call).
class _PersonSheet extends StatelessWidget {
  const _PersonSheet({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    Widget line(PNGlyph g, String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          PNIcon(g, size: 18, color: _blue),
          const SizedBox(width: 12),
          Expanded(child: Text(t, style: _t(14, FontWeight.w400, const Color(0xFFE8ECF8)))),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Talk to a person', style: _t(22, FontWeight.w600)),
        const SizedBox(height: 8),
        Text(
          online
              ? 'A member of our team joins this chat. They see what you’ve asked so far, so you don’t have to repeat it.'
              : 'Our chat team is back at 9 AM. Leave a message and we’ll reply here, or call us now.',
          style: _t(14, FontWeight.w400, _soft, 1.45),
        ),
        const SizedBox(height: 12),
        line(PNGlyph.messageSquare, 'Replies here, in this chat'),
        line(PNGlyph.clock, online ? 'Usually in a few minutes' : 'From 9 AM'),
        line(PNGlyph.shield, 'They’ll never ask for your PIN or a code'),
        const SizedBox(height: 18),
        if (online)
          _PrimaryButton(label: 'Connect me', onTap: () => Navigator.of(context).pop('connect'))
        else ...[
          _PrimaryButton(label: 'Leave a message', onTap: () => Navigator.of(context).pop('message')),
          const SizedBox(height: 10),
          _PrimaryButton(label: 'Call ${Brand.hotline}', outline: true, onTap: () => Navigator.of(context).pop('call')),
        ],
      ],
    );
  }
}

/// ☰: open chats first, then finished ones.
class _ChatsSheet extends StatelessWidget {
  const _ChatsSheet({required this.controller});
  final BuddyController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final open = c.open, past = c.past;
    Widget row(BuddyChat chat) => _Row(
      glyph: chat.withPerson ? PNGlyph.user : PNGlyph.messageSquare,
      title: chat.title,
      line: c.statusOf(chat),
      onTap: () => Navigator.of(context).pop(chat),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Past chats', style: _t(22, FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text('Your conversation history. Only you can see it.', style: _t(13, FontWeight.w400, _soft)),
                ],
              ),
            ),
            _RoundButton(
              label: 'Close',
              size: 34,
              onTap: () => Navigator.of(context).pop(),
              child: const PNIcon(PNGlyph.close, size: 16, color: PNFrost.text),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Flexible(
          child: open.isEmpty && past.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Your chats show up here.',
                    textAlign: TextAlign.center,
                    style: _t(14, FontWeight.w400, _soft),
                  ),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    if (open.isNotEmpty) ...[const _Caps('OPEN CHATS'), ...open.map(row), const SizedBox(height: 18)],
                    if (past.isNotEmpty) ...[const _Caps('FINISHED'), ...past.map(row)],
                  ],
                ),
        ),
      ],
    );
  }
}

/// New items rise and fade in.
class _FadeUp extends StatelessWidget {
  const _FadeUp({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
    builder: (_, v, child) => Opacity(
      opacity: v,
      child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: child),
    ),
    child: child,
  );
}
