import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/dashboard_assets.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../feedback/feedback_data.dart' show fraudHotline;
import '../onboarding/onboarding_ui.dart' show InfoLines, ObLabel, ObPage;
import '../transfer/flow_ui.dart';
import '../upgrade/upgrade_screen.dart' show ProofPicker, pickProof;
import 'buddy_data.dart';

/// Opens [card]'s existing flow and says how it ended (null: left part-way,
/// or nothing to note).
typedef BuddyFlowOpener = Future<BuddyReturn?> Function(BuildContext context, BuddyCard card);

/// NOW Buddy over Home: it slides up like the other modules. [showPast]:
/// straight to Past chats (the Dock's long-press).
Future<void> openNowBuddy(
  BuildContext context, {
  required BuddyController controller,
  required BuddyFlowOpener openFlow,
  bool showPast = false,
  ProofPicker? pickFile,
  BuddyTopic? topic,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: NowBuddyScreen(
        controller: controller,
        openFlow: openFlow,
        showPast: showPast,
        pickFile: pickFile,
        topic: topic,
      ),
    ),
  ),
);

// The chat's own colours (the bubbles), from the approved design.
const _botBubble = Color(0xFF5A3FB0);
const _myBubble = Color(0xFF2B1B57);
const _buddyViolet = Color(0xFF4A1FE0);
const _agentDisc = Color(0xFFF6B8CB);
const _neon = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFFD2FFB8), Color(0xFFB8FB9B), Color(0xFF6EE765)],
);

/// "NOW Buddy": the welcome (no messages yet) or a chat. Glass only on what
/// you can tap; messages, notes and events are not glass.
class NowBuddyScreen extends StatefulWidget {
  const NowBuddyScreen({
    super.key,
    required this.controller,
    required this.openFlow,
    this.showPast = false,
    this.topic,
    this.pickFile,
  });
  final BuddyController controller;
  final BuddyFlowOpener openFlow;
  final bool showPast;

  /// Opened from a place with its own questions (Wealth's month): its line
  /// and chips replace the general ones.
  final BuddyTopic? topic;

  /// The attach picker; null: the app's own ([pickProof]'s).
  final ProofPicker? pickFile;

  @override
  State<NowBuddyScreen> createState() => _NowBuddyScreenState();
}

class _NowBuddyScreenState extends State<NowBuddyScreen> {
  BuddyController get _c => widget.controller;
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();

  /// A file picked, waiting to be sent (the chip in the composer).
  ({String name, String detail})? _file;

  /// A flow is open from a card: one at a time.
  bool _flowOpen = false;
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _c.onPersonRequested = _talkToPerson;
    _text.addListener(() => setState(() {}));
    if (widget.showPast) WidgetsBinding.instance.addPostFrameCallback((_) => _pastChats());
  }

  @override
  void dispose() {
    if (_c.onPersonRequested == _talkToPerson) _c.onPersonRequested = null;
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ── Actions ──

  void _close() => popIfCurrent<void>(context);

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
    final f = await pickProof(context, photoName: 'Photo', pick: widget.pickFile);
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

  /// One chat with a person at a time: back to it, or the sheet.
  void _talkToPerson() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    if (_c.goToPersonChat()) return;
    _personSheet();
  }

  Future<void> _personSheet() async {
    final pick = await showGlassSheet<String>(context, builder: (ctx) => _PersonSheet(online: _c.online));
    if (!mounted) return;
    switch (pick) {
      case 'connect':
        _c.connect();
      case 'call':
        // TODO(now-buddy): open the dialler (tel:16218) once a launcher is added.
        showPNToast(context, 'Opens the phone to call $fraudHotline');
      case 'message':
        _c.leaveMessage();
    }
  }

  Future<void> _pastChats() async {
    final pick = await showGlassSheet<BuddyChat>(
      context,
      tall: true,
      builder: (ctx) => _ChatListSheet(
        title: 'Past chats',
        line: 'Finished chats, kept for 90 days. Only you can see them.',
        empty: 'Nothing here yet. Chats you finish show up here.',
        controller: _c,
        past: true,
      ),
    );
    if (pick != null && mounted) _c.openChat(pick, readOnly: true);
  }

  Future<void> _allOpen() async {
    final pick = await showGlassSheet<BuddyChat>(
      context,
      tall: true,
      builder: (ctx) => _ChatListSheet(
        title: 'Open chats',
        line: 'Still going. Pick up where you left off.',
        empty: '',
        controller: _c,
        past: false,
      ),
    );
    if (pick != null && mounted) _c.openChat(pick);
  }

  /// Keep the newest message in view.
  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(_scroll.position.maxScrollExtent, duration: PNMotion.base, curve: Curves.easeOutCubic);
  });

  // ── Building ──

  @override
  Widget build(BuildContext context) => PopScope(
    // However it closes, an unfinished chat stays in Open chats.
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _c.close();
    },
    child: ObPage(
      child: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final chat = _c.current;
          final count = (chat?.items.length ?? 0) + (_c.typing ? 1 : 0);
          if (count != _shown) {
            _shown = count;
            _toBottom();
          }
          return Column(
            children: [
              FlowHeader(
                title: 'NOW',
                accent: ' Buddy',
                onClose: _close,
                onTitleHold: () => _showBuddyDemo(context, _c),
                trailing: Opacity(
                  // Faint (still tappable) with nothing in it.
                  opacity: _c.hasPast ? 1 : .45,
                  child: GlassCircleButton(icon: PNGlyph.clock, label: 'Past chats', size: 44, onTap: _pastChats),
                ),
              ),
              Expanded(child: chat == null ? _welcome(context) : _chat(context, chat)),
              if (chat == null) _chips(context),
              _footer(context, chat),
            ],
          );
        },
      ),
    ),
  );

  Widget _welcome(BuildContext context) {
    final c = context.pn.colors;
    final open = _c.open;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(PNSpace.edge + 6, open.isEmpty ? 40 : 24, PNSpace.edge, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(alignment: Alignment.centerLeft, child: _BuddyLogo()),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Hi ${_c.firstName},\n'),
                TextSpan(
                  text: 'how can I help?',
                  style: TextStyle(color: c.accentWord),
                ),
              ],
            ),
            style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 30, height: 1.15),
          ),
          const SizedBox(height: 10),
          Text(
            widget.topic?.intro ?? 'Ask about your account, payments or the app. I’ll take you to the right place.',
            style: PNTypography.body.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 22),
          _GlassRow(
            glyph: PNGlyph.user,
            title: 'Talk to a person',
            line: _c.online ? 'Our team usually replies in a few minutes' : 'Back at 9 AM · or call $fraudHotline',
            onTap: _talkToPerson,
            standalone: true,
          ),
          if (open.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'OPEN CHATS',
                      style: PNTypography.caption2Medium.copyWith(color: c.textSecondary, letterSpacing: 1.2),
                    ),
                  ),
                  if (open.length > 2)
                    PNPressable(
                      onTap: _allOpen,
                      scale: .96,
                      semanticLabel: 'See all ${open.length} open chats',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          'See all ${open.length} ›',
                          style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            _ChatGroup(controller: _c, chats: open.take(2).toList(), onPick: _c.openChat),
          ],
        ],
      ),
    );
  }

  Widget _chips(BuildContext context) => SizedBox(
    height: 40,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: PNSpace.edge),
      children: [
        for (final s in widget.topic?.questions ??
            const [
              'How do I add a payee?',
              'Trouble paying a bill',
              'Raise a complaint',
              'What’s my balance?',
            ])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FlowChip(label: s, onTap: () => _c.send(s)),
          ),
      ],
    ),
  );

  Widget _chat(BuildContext context, BuddyChat chat) => SingleChildScrollView(
    controller: _scroll,
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in chat.items)
          _FadeUp(
            key: ObjectKey(item),
            child: Padding(padding: const EdgeInsets.only(bottom: 10), child: _item(context, chat, item)),
          ),
        if (_c.typing)
          const _FadeUp(
            key: ValueKey('typing'),
            child: _Row(speaker: _Speaker.buddy, child: _TypingDots()),
          ),
      ],
    ),
  );

  Widget _item(BuildContext context, BuddyChat chat, BuddyItem item) {
    final c = context.pn.colors;
    final live = !_c.readOnly;
    return switch (item) {
      BuddyMine(:final text) => _Row(
        speaker: _Speaker.me,
        child: _Bubble(text: text, mine: true),
      ),
      BuddyFile(:final name, :final detail) => _Row(
        speaker: _Speaker.me,
        child: _FileBubble(name: name, detail: detail),
      ),
      BuddyBot(:final text) => _Row(
        speaker: _Speaker.buddy,
        child: _Bubble(text: text),
      ),
      BuddyAgent(:final text) => _Row(
        speaker: _Speaker.agent,
        agentName: _c.agentName,
        child: _Bubble(text: text, caption: '${_c.agentName} · Prime Bank'),
      ),
      BuddyQuick(:final options) => Padding(
        padding: const EdgeInsets.only(left: 36),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, key) in options)
              _QuickChip(
                label: label,
                onTap: live ? () => _c.send(label, key: key) : null,
              ),
          ],
        ),
      ),
      BuddyCardItem(:final card) => Padding(
        padding: const EdgeInsets.only(left: 36),
        child: _FlowCard(card: card, onTap: live ? () => _openFlow(card) : null),
      ),
      BuddyNote(:final text, :final link) => Padding(
        padding: const EdgeInsets.only(left: 36),
        child: _Note(text: text, link: link),
      ),
      BuddyEvent(:final text) => Semantics(
        label: text,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ),
      ),
      BuddyWaiting(:final place, :final minutes) => _Waiting(place: place, minutes: minutes),
      BuddyEnd() => _EndBlock(agentName: _c.agentName, onReopen: _c.reopen, onNew: _c.startNew),
    };
  }

  /// The composer; a finished chat says so instead; a chat the person
  /// closed has its end block in the chat and no composer.
  Widget _footer(BuildContext context, BuddyChat? chat) {
    final c = context.pn.colors;
    final pad = EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8);
    if (chat != null && chat.closedByAgent) return SizedBox(height: MediaQuery.paddingOf(context).bottom);
    if (chat != null && _c.readOnly) {
      return Padding(
        padding: pad,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This chat is finished.',
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 10),
            PNButton(label: 'Start a new chat', size: PNButtonSize.lg, expand: true, onPressed: _c.startNew),
          ],
        ),
      );
    }
    final canSend = _text.text.trim().isNotEmpty || _file != null;
    final hint = chat?.agent == AgentState.live ? 'Message ${_c.agentName}' : 'Ask NOW Buddy';
    return Padding(
      padding: pad,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_file case final f?)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                child: _FileChip(name: f.name, onRemove: () => setState(() => _file = null)),
              ),
            Row(
              children: [
                GlassCircleButton(icon: PNGlyph.paperclip, label: 'Attach a file', size: 40, onTap: _attach),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    key: const ValueKey('buddy-field'),
                    controller: _text,
                    focusNode: _focus,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 15),
                    decoration: InputDecoration.collapsed(
                      hintText: hint,
                      hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 15),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Opacity(
                  opacity: canSend ? 1 : .45,
                  child: GlassCircleButton(
                    icon: PNGlyph.arrowRight,
                    label: 'Send',
                    size: 40,
                    onTap: canSend ? _send : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── The landing logo ──

/// The Buddy mark, no circle: NOW's neon gradient, with a soft green glow
/// shaped like the mark (a blurred copy under it, a little lower).
class _BuddyLogo extends StatelessWidget {
  const _BuddyLogo();

  // The asset has room around the mark: this draws the mark ~46pt wide.
  static const _w = 86.0;

  @override
  Widget build(BuildContext context) {
    Widget mark(Shader Function(Rect) shader) => ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: shader,
      child: Image.asset(DashAssets.aiLogo, width: _w, fit: BoxFit.contain),
    );
    return ExcludeSemantics(
      // The mark starts ~22% into the image: line its left edge up with the
      // greeting, and lift it into the space above.
      child: Transform.translate(
        offset: const Offset(-_w * .22, -10),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.translate(
              offset: const Offset(0, 6),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                child: mark(
                  (r) => const LinearGradient(colors: [Color(0x7382EA6E), Color(0x7382EA6E)]).createShader(r),
                ),
              ),
            ),
            mark((r) => _neon.createShader(r)),
          ],
        ),
      ),
    );
  }
}

// ── Rows and lists ──

/// A tappable glass row: a glyph tile, title, line, chevron.
class _GlassRow extends StatelessWidget {
  const _GlassRow({
    required this.glyph,
    required this.title,
    required this.line,
    required this.onTap,
    this.standalone = false,
    this.lineColor,
    this.dot = false,
    this.spoken,
  });
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback onTap;

  /// Its own glass card (Talk to a person); otherwise a row in a group.
  final bool standalone;
  final Color? lineColor;

  /// A person replied: a green dot on the tile.
  final bool dot;
  final String? spoken;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              GlyphAvatar(glyph),
              if (dot)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.accentWord,
                      border: Border.all(color: const Color(0xFF2B1B57), width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                ),
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (lineColor == null ? PNTypography.caption2 : PNTypography.caption2Medium).copyWith(
                    color: lineColor ?? c.textSecondary,
                    fontWeight: lineColor == null ? null : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
        ],
      ),
    );
    final body = standalone
        ? Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
            ),
            child: row,
          )
        : row;
    return PNPressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      scale: .98,
      semanticLabel: spoken ?? '$title, $line',
      child: ColoredBox(color: Colors.transparent, child: body),
    );
  }
}

/// Chats as one glass group of rows (open or past).
class _ChatGroup extends StatelessWidget {
  const _ChatGroup({required this.controller, required this.chats, required this.onPick, this.past = false});
  final BuddyController controller;
  final List<BuddyChat> chats;
  final ValueChanged<BuddyChat> onPick;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
      ),
      child: Column(
        children: [
          for (final (i, chat) in chats.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
            past ? _pastRow(context, chat) : _openRow(chat),
          ],
        ],
      ),
    );
  }

  Widget _openRow(BuddyChat chat) {
    final status = controller.statusOf(chat);
    final spokenStatus = status.replaceAll('min ago', 'minutes ago').replaceAll('hr ago', 'hours ago');
    return _GlassRow(
      glyph: chat.agent == AgentState.none ? PNGlyph.messageSquare : PNGlyph.user,
      title: chat.title,
      line: status,
      lineColor: chat.unread ? const Color(0xFFB4EC98) : null,
      dot: chat.unread,
      spoken: '${chat.title}, $spokenStatus${chat.unread ? ', new reply' : ''}',
      onTap: () => onPick(chat),
    );
  }

  Widget _pastRow(BuildContext context, BuddyChat chat) {
    final c = context.pn.colors;
    final status = controller.statusOf(chat);
    final when = controller.ago(chat.updated) == 'yesterday' ? 'Yesterday' : BuddyController.dayMonth(chat.updated);
    return PNPressable(
      onTap: () => onPick(chat),
      scale: .98,
      semanticLabel: '${chat.title}, $status, $when',
      child: ColoredBox(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(chat.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                    Text(status, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              Text(when, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              const SizedBox(width: 8),
              PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// Past chats / Open chats: a tall sheet. Returns the chat picked.
class _ChatListSheet extends StatelessWidget {
  const _ChatListSheet({
    required this.title,
    required this.line,
    required this.empty,
    required this.controller,
    required this.past,
  });
  final String title;
  final String line;
  final String empty;
  final BuddyController controller;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final chats = past ? controller.past : controller.open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 14),
        Expanded(
          child: chats.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Text(
                    empty,
                    textAlign: TextAlign.center,
                    style: PNTypography.body.copyWith(color: c.textSecondary),
                  ),
                )
              : SingleChildScrollView(
                  child: _ChatGroup(
                    controller: controller,
                    chats: chats,
                    past: past,
                    onPick: (chat) => popIfCurrent(context, chat),
                  ),
                ),
        ),
      ],
    );
  }
}

// ── Messages ──

enum _Speaker { me, buddy, agent }

/// A message's row: Buddy and the person on the left with their avatar,
/// you on the right. Up to ~80% wide.
class _Row extends StatelessWidget {
  const _Row({required this.speaker, required this.child, this.agentName = 'Nusrat'});
  final _Speaker speaker;
  final Widget child;
  final String agentName;

  @override
  Widget build(BuildContext context) {
    final max = MediaQuery.sizeOf(context).width * .8;
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: max),
      child: child,
    );
    if (speaker == _Speaker.me) return Align(alignment: Alignment.centerRight, child: bubble);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        speaker == _Speaker.buddy ? const _BuddyAvatar() : _AgentAvatar(name: agentName),
        const SizedBox(width: 8),
        Flexible(child: bubble),
      ],
    );
  }
}

class _BuddyAvatar extends StatelessWidget {
  const _BuddyAvatar();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 28,
      height: 28,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
      padding: const EdgeInsets.all(5),
      child: ColorFiltered(
        colorFilter: const ColorFilter.mode(_buddyViolet, BlendMode.srcIn),
        child: Image.asset(DashAssets.aiLogo, fit: BoxFit.contain),
      ),
    ),
  );
}

class _AgentAvatar extends StatelessWidget {
  const _AgentAvatar({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: _agentDisc),
      child: Text('NA', style: PNTypography.caption3Semi.copyWith(color: PNPalette.ink, fontSize: 9.5)),
    ),
  );
}

/// A speech bubble. Buddy's and the person's are violet, a small tail by
/// their avatar; yours are dark with a light rim. Not glass.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.text, this.mine = false, this.caption});
  final String text;
  final bool mine;

  /// "Nusrat · Prime Bank", over a person's message.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final who = mine ? 'You' : (caption == null ? 'NOW Buddy' : caption!.split(' · ').first);
    return Semantics(
      label: '$who: $text',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
        decoration: BoxDecoration(
          color: mine ? _myBubble : _botBubble,
          border: mine ? Border.all(color: Colors.white.withValues(alpha: .18)) : null,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 6),
            bottomRight: Radius.circular(mine ? 6 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (caption != null) ...[
              Text(caption!, style: PNTypography.caption3.copyWith(color: Colors.white.withValues(alpha: .75))),
              const SizedBox(height: 2),
            ],
            Text(text, style: PNTypography.body.copyWith(color: Colors.white, fontSize: 14.5)),
          ],
        ),
      ),
    );
  }
}

class _FileBubble extends StatelessWidget {
  const _FileBubble({required this.name, required this.detail});
  final String name;
  final String detail;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'You sent a file: $name, $detail',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: _myBubble,
        border: Border.all(color: Colors.white.withValues(alpha: .18)),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(18),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(6),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PNIcon(PNGlyph.fileText, size: 20, color: Colors.white),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 13.5),
                ),
                Text(detail, style: PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .7))),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Buddy is writing: three dots in a Buddy bubble.
class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _a.stop();
    } else if (!_a.isAnimating) {
      _a.repeat();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'NOW Buddy is typing',
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: const BoxDecoration(
        color: _botBubble,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(18),
          topRight: Radius.circular(18),
          bottomLeft: Radius.circular(6),
          bottomRight: Radius.circular(18),
        ),
      ),
      child: _Dots(animation: _a),
    ),
  );
}

class _Dots extends AnimatedWidget {
  const _Dots({required Animation<double> animation}) : super(listenable: animation);

  @override
  Widget build(BuildContext context) {
    final t = (listenable as Animation<double>).value;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Opacity(
            opacity: .35 + .65 * (1 - ((t * 3 - i).abs() % 3).clamp(0, 1)),
            child: Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
            ),
          ),
        ],
      ],
    );
  }
}

/// An answer to tap under Buddy's question (glass: it's tappable).
class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: label,
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .5),
          border: Border.all(color: c.accentWord.withValues(alpha: .45)),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
        ),
      ),
    );
  }
}

/// How Buddy sends you to a flow: a glass card with a green rim and a solid
/// green disc.
class _FlowCard extends StatelessWidget {
  const _FlowCard({required this.card, required this.onTap});
  final BuddyCard card;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${card.title}, ${card.line}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
          border: Border.all(color: c.accentWord.withValues(alpha: .55)),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: c.accentWord),
              child: Center(child: PNIcon(card.glyph, size: 17, color: PNPalette.ink)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(card.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(card.line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textPrimary),
          ],
        ),
      ),
    );
  }
}

/// What happened in a flow: a shield and a line (not glass), with a link.
class _Note extends StatelessWidget {
  const _Note({required this.text, this.link});
  final String text;
  final ({String label, VoidCallback onTap})? link;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: PNIcon(PNGlyph.shield, size: 14, color: c.accentWord),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        ),
        if (link case final l?)
          PNPressable(
            onTap: l.onTap,
            scale: .95,
            semanticLabel: l.label,
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Text(
                l.label,
                style: PNTypography.caption1Semi.copyWith(
                  color: c.textPrimary,
                  decoration: TextDecoration.underline,
                  decorationColor: c.textPrimary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Waiting for a person (not glass): dots, then where you are in line.
class _Waiting extends StatelessWidget {
  const _Waiting({required this.place, required this.minutes});
  final int place;
  final int minutes;

  static String _ordinal(int n) => switch (n) {
    1 => '1st',
    2 => '2nd',
    3 => '3rd',
    _ => '${n}th',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final line =
        'You’re ${_ordinal(place)} in line · about $minutes min. You can leave; we’ll let you know when they reply.';
    return Semantics(
      liveRegion: true,
      label: 'Connecting you to a person. $line',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: Column(
          children: [
            const _TypingDotsBare(),
            const SizedBox(height: 10),
            Text('Connecting you to a person', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text(
              line,
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingDotsBare extends StatefulWidget {
  const _TypingDotsBare();

  @override
  State<_TypingDotsBare> createState() => _TypingDotsBareState();
}

class _TypingDotsBareState extends State<_TypingDotsBare> with SingleTickerProviderStateMixin {
  late final _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _a.stop();
    } else if (!_a.isAnimating) {
      _a.repeat();
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Dots(animation: _a);
}

/// "Nusrat closed this chat." with Reopen and Start a new chat.
class _EndBlock extends StatelessWidget {
  const _EndBlock({required this.agentName, required this.onReopen, required this.onNew});
  final String agentName;
  final VoidCallback onReopen;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          Text('$agentName closed this chat.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PNButton.secondary(label: 'Reopen', expand: true, onPressed: onReopen),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PNButton(label: 'Start a new chat', expand: true, onPressed: onNew),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The picked file in the composer, with ✕.
class _FileChip extends StatelessWidget {
  const _FileChip({required this.name, required this.onRemove});
  final String name;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: c.textPrimary.withValues(alpha: .1)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PNIcon(PNGlyph.fileText, size: 14, color: c.textPrimary),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 200),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
            ),
          ),
          PNPressable(
            onTap: onRemove,
            scale: .9,
            semanticLabel: 'Remove $name',
            child: SizedBox.square(
              dimension: 32,
              child: Center(child: PNIcon(PNGlyph.close, size: 12, color: c.textPrimary)),
            ),
          ),
        ],
      ),
    );
  }
}

/// New messages fade up (~200ms) once.
class _FadeUp extends StatelessWidget {
  const _FadeUp({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 8 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

// ── Talk to a person ──

/// Online: Connect me. After hours: Call 16218, or a message for the
/// morning. Returns 'connect', 'call' or 'message'.
class _PersonSheet extends StatelessWidget {
  const _PersonSheet({required this.online});
  final bool online;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Talk to a person', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 6),
        if (online) ...[
          Text(
            'A member of our team joins this chat. They see what you’ve asked so far, so you don’t have to repeat it.',
            style: PNTypography.body.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 16),
          const InfoLines([
            (PNGlyph.messageSquare, 'Replies here, in this chat'),
            (PNGlyph.clock, 'Usually in a few minutes'),
            (PNGlyph.shield, 'They’ll never ask for your mPIN or a code'),
          ]),
          const SizedBox(height: 8),
          PNButton(
            label: 'Connect me',
            size: PNButtonSize.lg,
            expand: true,
            onPressed: () => popIfCurrent(context, 'connect'),
          ),
        ] else ...[
          Text(
            'Our chat team is back at 9 AM. For something urgent, call us any time.',
            style: PNTypography.body.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: c.textPrimary.withValues(alpha: .06),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('24/7 helpline', style: PNTypography.body.copyWith(color: c.textSecondary)),
                ),
                Text(fraudHotline, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PNButton(
            label: 'Call $fraudHotline',
            size: PNButtonSize.lg,
            expand: true,
            onPressed: () => popIfCurrent(context, 'call'),
          ),
          PNTextButton(label: 'Leave a message for the morning', onTap: () => popIfCurrent(context, 'message')),
        ],
      ],
    );
  }
}

// ── Demo (hold the title) ──

Future<void> _showBuddyDemo(BuildContext context, BuddyController b) => showGlassSheet<void>(
  context,
  tall: true,
  builder: (ctx) => ListenableBuilder(
    listenable: b,
    builder: (ctx, _) {
      final c = ctx.pn.colors;
      Widget toggle(String label, String line, bool value, ValueChanged<bool> on) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                    Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                  ],
                ),
              ),
              CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: on),
            ],
          ),
        ),
      );
      final glass = BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
      );
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          Row(
            children: [
              Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x80F5A524)),
                ),
                child: Text(
                  'Demo only',
                  style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: glass,
            child: Column(
              children: [
                toggle('Has past chats', 'Off: none (the clock is faint)', b.hasPast, b.setHasPast),
                Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                toggle('Chat team is online', 'Off: after hours (call or leave a message)', b.online, b.setOnline),
              ],
            ),
          ),
          const ObLabel('Open chats'),
          PNSegmented<int>(
            value: b.seededOpen,
            onChanged: b.seedOpen,
            items: const [
              (value: 0, label: 'None', icon: null),
              (value: 1, label: 'One', icon: null),
              (value: 2, label: 'Two', icon: null),
              (value: 4, label: 'Four', icon: null),
            ],
          ),
          const SizedBox(height: 16),
          PNButton.secondary(
            label: 'Start over',
            expand: true,
            onPressed: () {
              b.startOver();
              popIfCurrent<void>(ctx);
            },
          ),
          const SizedBox(height: 10),
          Text(
            'In the demo a person joins ~2 seconds after Connect me, answers each message, and closes the chat after '
            'their second reply.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ],
      );
    },
  ),
);
