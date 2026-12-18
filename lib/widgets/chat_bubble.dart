import 'package:flutter/material.dart';

import '../design/motion.dart';
import '../design/neon_tokens.dart';
import '../design/neon_widgets.dart' show NeonLoader;

/// ─────────────────────────────────────────────────────────────────────────
///  CHAT'S OWN PIECES (2026-09-30, the client's neon reference). The
///  one-to-one thread and the group drew their bubbles, composers and
///  badges twice, each a little differently (a filled violet bubble here,
///  a 22 % tint there). One set now, lit by hierarchy:
///   * what YOU sent is the brand gradient with a soft halo — the one lit
///     thing in a row of messages;
///   * what arrived is a dark elevated surface with a thin rim;
///   * the composer's rim lights up while you type into it, and its send
///     button is the screen's primary action — it glows.
/// ─────────────────────────────────────────────────────────────────────────

/// The sent bubble's two stops: the accent and its partner, each deep
/// enough that [ChatBubble.ink] reads on it at 4.5:1 (the accentFill rule,
/// applied to both ends of the gradient — the default Electric blue took
/// white words at only 3.3:1).
List<Color> chatSentStops() {
  final ink = Neon.onAccent;
  final key = Object.hash(Neon.violet.toARGB32(), Neon.pink.toARGB32(), ink.toARGB32());
  if (key != _stopsKey) {
    _stopsKey = key;
    _stops = [Neon.accentFill, _readable(Neon.pink, ink)];
  }
  return _stops!;
}

int? _stopsKey;
List<Color>? _stops;

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// [c] stepped darker (white words) or lighter (dark words) until [ink]
/// reads on it.
Color _readable(Color c, Color ink) {
  final darker = ink.computeLuminance() > 0.5;
  var h = HSLColor.fromColor(c);
  var out = c;
  var guard = 0;
  while (_contrast(out, ink) < 4.5 && guard++ < 100) {
    h = h.withLightness((h.lightness + (darker ? -0.01 : 0.01)).clamp(0.0, 1.0));
    out = h.toColor();
  }
  return out;
}

/// One message. [mine]: the brand gradient with its halo, tail bottom
/// right; otherwise the elevated surface with a rim, tail bottom left.
/// A long press ([onLongPress]) dips it under the finger.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.mine,
    required this.child,
    this.onLongPress,
    this.maxWidthFactor = 0.78,
    this.at = 0,
    this.tail = true,
    this.assisted = false,
  });

  final bool mine;
  final Widget child;

  /// The last bubble of a run from one side (2026-12-18, the quiet chat):
  /// only it gets the tail corner, the time and the wider gap below, so a
  /// run of messages reads as one block.
  final bool tail;

  /// Written by an assistant, not typed (an automatic reply): a neutral
  /// bubble with an accent hairline, so it never passes for the person.
  final bool assisted;

  /// When it was sent (ms); shown small under the words. 0 = no time.
  final int at;

  static String clock(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'am' : 'pm'}';
  }
  final VoidCallback? onLongPress;

  /// The widest it may be, as a share of the screen.
  final double maxWidthFactor;

  /// Words on a bubble.
  static Color ink(bool mine, {bool assisted = false}) =>
      mine && !assisted ? Neon.onAccent : Neon.textHi;

  /// Quieter words on a bubble (a label, a deleted note).
  static Color quietInk(bool mine, {bool assisted = false}) =>
      mine && !assisted ? Neon.onAccent.withValues(alpha: 0.78) : Neon.textLo;

  @override
  Widget build(BuildContext context) {
    // THE QUIET BUBBLE (2026-12-18): flat. Yours one solid accent (no
    // gradient, no halo); theirs the card surface with a hairline.
    const r = Radius.circular(18), small = Radius.circular(5);
    final radius = BorderRadius.only(
      topLeft: r,
      topRight: r,
      bottomLeft: !mine && tail ? small : r,
      bottomRight: mine && tail ? small : r,
    );
    final solid = mine && !assisted;
    final bubble = Container(
      margin: EdgeInsets.only(top: 1.5, bottom: tail ? 7 : 1.5),
      padding: const EdgeInsets.fromLTRB(13, 8, 13, 8),
      constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * maxWidthFactor),
      decoration: BoxDecoration(
        // At night the accent is taken a third of the way toward the
        // card, so a screen of your own messages is not one bright block
        // (darker, so white words read even better).
        color: solid
            ? (Neon.isDark
                ? Color.lerp(Neon.accentFill, Neon.surfaceHigh, 0.35)!
                : Neon.accentFill)
            : Neon.isDark
                ? Neon.surfaceHigh
                : Neon.surface,
        borderRadius: radius,
        border: solid
            ? null
            : Border.all(
                color: assisted
                    ? Neon.violet.withValues(alpha: 0.45)
                    : Neon.line,
                width: assisted ? 1 : 0.8),
      ),
      child: at <= 0 || !tail
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(alignment: Alignment.centerLeft, widthFactor: 1, child: child),
                const SizedBox(height: 3),
                Text(clock(at),
                    style: TextStyle(
                        color: quietInk(mine, assisted: assisted),
                        fontSize: 12,
                        height: 1)),
              ],
            ),
    );
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Tappable(
        onLongPress: onLongPress,
        scale: 0.98,
        tapHint: null,
        // The menu gives its own tick.
        haptic: false,
        child: bubble,
      ),
    );
  }
}

/// The unread count on a chat row: a small lit pill (an important state,
/// so it glows).
class ChatUnreadBadge extends StatelessWidget {
  const ChatUnreadBadge(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count unread',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 22),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: Neon.accentFill,
          borderRadius: BorderRadius.circular(Neon.rPill),
        ),
        child: Text('$count',
            textAlign: TextAlign.center,
            style: NeonType.manrope(NeonType.caption, FontWeight.w700)
                .copyWith(color: Neon.onAccent)),
      ),
    );
  }
}

/// A person's round (their initial) or a group's (its [icon]) — on the
/// raised surface, with a thin brand rim. [selected] (picked for a new
/// group): the brand gradient with a tick, and its light.
class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    this.name = '',
    this.icon,
    this.selected = false,
    this.radius = 23,
  });

  final String name;
  final IconData? icon;
  final bool selected;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final d = radius * 2;
    final initial =
        name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return ExcludeSemantics(
      child: AnimatedContainer(
        duration: Motion.reduced(context) ? Duration.zero : Motion.short,
        curve: Motion.easeMove,
        width: d,
        height: d,
        alignment: Alignment.center,
        // Neutral (2026-12-18): a plain raised disc and a hairline; only a
        // picked contact takes the accent.
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: selected ? Neon.accentFill : Neon.surfaceHigh,
          border: Border.all(
              color: selected ? Neon.accentFill : Neon.lineBright, width: 1),
        ),
        child: selected
            ? Icon(Icons.check_rounded, color: Neon.onAccent, size: radius)
            : icon != null
                ? Icon(icon, color: Neon.textLo, size: radius * 0.95)
                : Text(initial,
                    style: NeonType.manrope(radius * 0.78, FontWeight.w600)
                        .copyWith(color: Neon.textHi)),
      ),
    );
  }
}

/// The box you type a message into and its send button. The rim lights
/// (the brand's two colours, with a soft halo) while the box has the
/// keyboard; the send button is the brand gradient and glows — strongest
/// when there is something to send. [sending]: the button waits, turning.
class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.onSend,
    this.onHoldSend,
    this.hintText = 'Message…',
    this.sending = false,
    this.sendIcon = Icons.send_rounded,
    this.textCapitalization = TextCapitalization.sentences,
  });

  final TextEditingController controller;
  final VoidCallback onSend;

  /// Holding the send button (e.g. "Send as Urgent"); null = no hold action.
  final VoidCallback? onHoldSend;
  final String hintText;
  final bool sending;
  final IconData sendIcon;
  final TextCapitalization textCapitalization;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _ready = widget.controller.text.trim().isNotEmpty;
    _focus.addListener(_changed);
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(ChatComposer old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  bool _lit = false, _ready = false;

  void _changed() {
    final lit = _focus.hasFocus;
    final ready = widget.controller.text.trim().isNotEmpty;
    if (lit != _lit || ready != _ready) {
      setState(() {
        _lit = lit;
        _ready = ready;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final still = Motion.reduced(context);
    final rimColor =
        _lit ? Neon.violet.withValues(alpha: 0.6) : Neon.lineBright;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: AnimatedContainer(
            duration: still ? Duration.zero : Motion.short,
            curve: Motion.easeMove,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: rimColor,
            ),
            padding: const EdgeInsets.all(1),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Neon.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                minLines: 1,
                maxLines: 4,
                // Single-line to the keyboard, so its Send key sends (a
                // multi-line field makes Android type a newline instead).
                keyboardType: TextInputType.text,
                textInputAction: TextInputAction.send,
                textCapitalization: widget.textCapitalization,
                onSubmitted: (_) => widget.onSend(),
                onEditingComplete: () {},
                style: NeonType.manrope(NeonType.callout, FontWeight.w400)
                    .copyWith(color: Neon.textHi),
                cursorColor: Neon.violet,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: widget.hintText,
                  hintStyle: TextStyle(color: Neon.textDim),
                  hintMaxLines: 1,
                  filled: false,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        _SendButton(
          icon: widget.sendIcon,
          busy: widget.sending,
          ready: _ready,
          onPressed: widget.onSend,
          onHold: widget.onHoldSend,
        ),
      ],
    );
  }
}

class _SendButton extends StatelessWidget {
  const _SendButton({
    required this.icon,
    required this.busy,
    required this.ready,
    required this.onPressed,
    this.onHold,
  });

  final IconData icon;
  final bool busy, ready;
  final VoidCallback onPressed;
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    final button = AnimatedContainer(
      duration: Motion.reduced(context) ? Duration.zero : Motion.short,
      curve: Motion.easeMove,
      width: 48,
      height: 48,
      alignment: Alignment.center,
      // Lit only when there is something to send (2026-12-18): an empty
      // box shows a quiet button, so the screen has no false call to act.
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: ready || busy ? Neon.accentFill : Neon.surfaceHigh,
      ),
      child: busy
          ? const NeonLoader.inline(semanticLabel: 'Sending')
          : Icon(icon,
              color: ready ? Neon.onAccent : Neon.textDim, size: 21),
    );
    // Busy, it is the turning ring, which says "Sending" itself.
    return Tappable(
      onTap: busy ? null : onPressed,
      onLongPress: busy ? null : onHold,
      scale: 0.92,
      semanticLabel: 'Send',
      tapHint: 'send',
      child: button,
    );
  }
}


/// ─────────────────────────────────────────────────────────────────────────
///  DAYS AND TIMES (2026-12-18). One wording for the chat list and the
///  conversations: "9:41" today, "Yesterday", a weekday this week, then
///  "5 Dec" (and "5 Dec 2025" in another year). Number-only dates
///  ("5/12") read as either day or month.
/// ─────────────────────────────────────────────────────────────────────────
const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

/// Whole days between [ms] and today (0 = today, 1 = yesterday).
int _daysAgo(int ms, DateTime now) => _dayOf(now)
    .difference(_dayOf(DateTime.fromMillisecondsSinceEpoch(ms)))
    .inDays;

/// The time on a chat-list row.
String chatListTime(int ms, {DateTime? now}) {
  if (ms <= 0) return '';
  final n = now ?? DateTime.now();
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  final ago = _daysAgo(ms, n);
  if (ago <= 0) return ChatBubble.clock(ms);
  if (ago == 1) return 'Yesterday';
  if (ago < 7) return _days[t.weekday - 1];
  return t.year == n.year
      ? '${t.day} ${_months[t.month - 1]}'
      : '${t.day} ${_months[t.month - 1]} ${t.year}';
}

/// The label between days in a conversation.
String chatDayLabel(int ms, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  final ago = _daysAgo(ms, n);
  if (ago <= 0) return 'Today';
  if (ago == 1) return 'Yesterday';
  final d = '${_days[t.weekday - 1]} ${t.day} ${_months[t.month - 1]}';
  return t.year == n.year ? d : '$d ${t.year}';
}

/// Two times on the same calendar day.
bool chatSameDay(int a, int b) {
  if (a <= 0 || b <= 0) return true;
  return _dayOf(DateTime.fromMillisecondsSinceEpoch(a)) ==
      _dayOf(DateTime.fromMillisecondsSinceEpoch(b));
}

/// Whether the message at [i] ends a run: the next one is from someone
/// else ([who]: the side, or the sender in a group), another day, or more
/// than five minutes later.
bool chatEndsRun<T>(List<T> items, int i, Object Function(T) who,
    int Function(T) at) {
  if (i >= items.length - 1) return true;
  final a = items[i], b = items[i + 1];
  if (who(a) != who(b)) return true;
  final ta = at(a), tb = at(b);
  if (!chatSameDay(ta, tb)) return true;
  return (tb - ta).abs() > 5 * 60 * 1000;
}

/// An assistant's summary as the server writes it ("… | Action: … | By:
/// …"): each part on its own line.
String chatDisplayText(String text) =>
    text.replaceAll(RegExp(r'\s+\|\s+'), '\n');

/// "Today", "Yesterday", "Mon 15 Dec" — centred between days.
class ChatDaySeparator extends StatelessWidget {
  const ChatDaySeparator(this.ms, {super.key});
  final int ms;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 8),
        child: Center(
          child: Semantics(
            header: true,
            child: Text(
              chatDayLabel(ms),
              style: NeonType.manrope(12, FontWeight.w600)
                  .copyWith(color: Neon.textDim, letterSpacing: 0.2),
            ),
          ),
        ),
      );
}

/// A deleted message: one small grey line on its side, not a bubble.
class ChatDeletedNote extends StatelessWidget {
  const ChatDeletedNote({super.key, required this.mine});
  final bool mine;

  @override
  Widget build(BuildContext context) => Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.block_rounded, size: 13, color: Neon.textDim),
              const SizedBox(width: 5),
              Text('Message deleted',
                  style: TextStyle(
                      color: Neon.textDim,
                      fontSize: 13,
                      fontStyle: FontStyle.italic)),
            ],
          ),
        ),
      );
}

/// The line over a message an assistant wrote ("✦ Sent by Aira").
class ChatAssistedLabel extends StatelessWidget {
  const ChatAssistedLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, size: 12, color: Neon.violet),
            const SizedBox(width: 4),
            Flexible(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: NeonType.manrope(12, FontWeight.w600)
                      .copyWith(color: Neon.violet)),
            ),
          ],
        ),
      );
}
