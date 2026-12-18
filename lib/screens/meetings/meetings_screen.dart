import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/apple_kit.dart';
import '../../design/dock_metrics.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../services/app_feedback.dart';
import '../../services/meetings_service.dart';
import 'meeting_detail_screen.dart';
import 'meeting_recorder_screen.dart';
import '../../design/motion.dart';
import '../../services/api_service.dart';
import '../../widgets/chat_bubble.dart';
import '../../models/brief.dart' show cleanMessageText;
import '../chat_group_screen.dart';
import '../chat_new_screen.dart';
import '../chat_screen.dart' show ChatThreadScreen;
import '../../widgets/neon_cards.dart';

/// RECORDED MEETINGS — every recorded meeting and its minutes (a side
/// feature of Meetings since 2026-10-04).
class RecordedMeetingsScreen extends StatefulWidget {
  const RecordedMeetingsScreen({super.key});

  @override
  State<RecordedMeetingsScreen> createState() => _RecordedMeetingsScreenState();
}

class _RecordedMeetingsScreenState extends State<RecordedMeetingsScreen> {
  List<Map<String, dynamic>>? _items;
  bool _failed = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  /// [quiet] — the background poll: a miss keeps what is on screen.
  Future<void> _load({bool quiet = false}) async {
    final items = await MeetingsService.list();
    if (!mounted) return;
    if (items == null) {
      if (_items == null) {
        setState(() => _failed = true);
      } else if (!quiet) {
        AppFeedback.show("Unable to refresh. Please try again.",
            context: context, tone: FeedbackTone.error);
      }
      // A missed poll keeps polling while minutes are still being written,
      // or the row would stay on "Preparing the minutes…" until a pull.
      _poll?.cancel();
      if (_items?.any((m) => m['status'] == 'processing') == true) {
        _poll = Timer(const Duration(seconds: 10), () => _load(quiet: true));
      }
      return;
    }
    setState(() {
      _items = items;
      _failed = false;
    });
    // Minutes being written arrive on their own: look again every ~10 s
    // while any row is still processing.
    _poll?.cancel();
    if (items.any((m) => m['status'] == 'processing')) {
      _poll = Timer(const Duration(seconds: 10), () => _load(quiet: true));
    }
  }

  Future<void> _record() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MeetingRecorderScreen()));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    // Under the night sky, with the theme's lit FAB (2026-09-30).
    return NeonScaffold(
      appBar: appleAppBar(context, 'Recorded Meetings'),
      // One "Record" on an empty screen: the empty state's (2026-09-30).
      floatingActionButton: (_items?.isEmpty ?? true)
          ? null
          : FloatingActionButton.extended(
              onPressed: _record,
              icon: const Icon(Icons.fiber_manual_record_rounded),
              label: const Text('Record a Meeting'),
            ),
      body: SafeArea(child: StateSwitch.of(_body())),
    );
  }

  Widget _body() {
    final items = _items;
    if (items == null && _failed) {
      return NeonErrorState(
        message: "Unable to load your meetings.",
        onRetry: () {
          setState(() => _failed = false);
          _load();
        },
      );
    }
    if (items == null) return const NeonLoader.page();
    if (items.isEmpty) {
      return RefreshIndicator(
        color: Neon.violet,
        onRefresh: _load,
        child: ListView(children: [
          const SizedBox(height: 80),
          NeonEmptyState(
            icon: Icons.groups_rounded,
            title: 'No Meetings Recorded',
            body: 'Tap Record a Meeting or say "Record the minutes of this meeting". '
                'Minutes, decisions, and action items are ready when it ends.',
            actionLabel: 'Record a Meeting',
            actionIcon: Icons.fiber_manual_record_rounded,
            onAction: _record,
          ),
        ]),
      );
    }
    return RefreshIndicator(
      color: Neon.violet,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        itemCount: items.length,
        itemBuilder: (_, i) => _tile(items[i]),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> m) {
    final status = (m['status'] ?? 'done').toString();
    final at = DateTime.fromMillisecondsSinceEpoch(
        (m['created_at'] as num?)?.toInt() ?? 0);
    final mins = (((m['duration_s'] as num?) ?? 0) / 60).round();
    final actions = (m['actions'] as List?)?.length ?? 0;
    final sub = switch (status) {
      'processing' => 'Preparing the minutes…',
      'failed' => (m['summary'] ?? "Unable to process this recording.").toString(),
      _ => (m['summary'] ?? '').toString(),
    };
    final id = (m['id'] as num).toInt();
    // The row grows into its minutes (2026-09-30); one being written is lit
    // in the assistant's cyan, one that failed in amber.
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RimCard(
        tone: status == 'processing'
            ? NeonTone.tip
            : status == 'failed'
                ? NeonTone.warning
                : null,
        heroTag: meetingHeroTag(id),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MeetingDetailScreen(id: id, preview: m)));
          _load();
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text((m['title'] ?? 'Meeting').toString(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: NeonType.manrope(NeonType.callout, FontWeight.w600)
                        .copyWith(color: Neon.textHi)),
              ),
              if (status == 'processing')
                const NeonLoader.inline(
                    size: 14, semanticLabel: 'Preparing the minutes'),
            ]),
            const SizedBox(height: 3),
            Text(
              [
                '${at.day}/${at.month}',
                if (mins > 0) '$mins min',
                if (status == 'done' && actions > 0)
                  '$actions action item${actions == 1 ? '' : 's'}',
              ].join(' · '),
              style: TextStyle(color: Neon.textDim, fontSize: NeonType.caption),
            ),
            if (sub.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: status == 'failed'
                          ? Neon.warningInk
                          : status == 'processing'
                              ? Neon.cyanInk
                              : Neon.textLo,
                      fontSize: NeonType.footnote,
                      height: 1.4)),
            ],
          ],
        ),
      ),
    );
  }
}

/// MEETINGS (owner, 2026-10-04): the groups you meet and talk in, like
/// WhatsApp — create a group, chat, get a notification for every message.
/// Recording a meeting is a side feature, one card at the top.
class MeetingsScreen extends StatefulWidget {
  const MeetingsScreen({super.key});

  @override
  State<MeetingsScreen> createState() => _MeetingsScreenState();
}

class _GroupRow {
  _GroupRow(this.id, this.title, this.last, this.lastAt, this.unread, this.members);
  final int id, lastAt, unread, members;
  final String title, last;
}

class _ThreadRow {
  _ThreadRow(this.phone, this.name, this.last, this.lastAt, this.unread);
  final String phone, name, last;
  final int lastAt, unread;
}

class _MeetingsScreenState extends State<MeetingsScreen> {
  List<_GroupRow>? _groups;
  List<_ThreadRow> _threads = const [];
  int _recorded = 0;
  bool _failed = false;
  Timer? _poll;

  /// Search (2026-12-18): offered once there are enough chats to need it.
  final _search = TextEditingController();
  String _query = '';
  static const _searchFrom = 7;

  @override
  void initState() {
    super.initState();
    _load();
    ChatGroupScreen.pushed.addListener(_onPush);
    ChatThreadScreen.pushed.addListener(_onPush);
    // New messages and unread counts while the list is on screen. ON SCREEN
    // means this tab is the one shown (2026-11-25): a hidden tab stays built
    // (TabDeck keeps it Offstage with its tickers off) and its route is still
    // "current", so every open app asked the server three things every 15 s
    // from a screen nobody was looking at — 12 requests a minute per phone,
    // which is what filled a shared network address's limit. A push still
    // refreshes the list at once (_onPush).
    _poll = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      if (!TickerMode.valuesOf(context).enabled) return;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
      _load(quiet: true);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _poll?.cancel();
    ChatGroupScreen.pushed.removeListener(_onPush);
    ChatThreadScreen.pushed.removeListener(_onPush);
    super.dispose();
  }

  void _onPush() => _load(quiet: true);

  Future<void> _load({bool quiet = false}) async {
    final results = await Future.wait<Object?>([
      ApiService.getJson('/chat/groups'),
      MeetingsService.list(),
      ApiService.getJson('/chat/threads'),
    ]);
    if (!mounted) return;
    final g = results[0] as Map<String, dynamic>?;
    final meetings = results[1] as List?;
    final t = results[2] as Map<String, dynamic>?;
    if (g == null && t == null) {
      if (_groups == null) {
        setState(() => _failed = true);
      } else if (!quiet) {
        AppFeedback.show("Unable to refresh. Please try again.",
            context: context, tone: FeedbackTone.error);
      }
      return;
    }
    setState(() {
      _failed = false;
      _recorded = meetings?.length ?? _recorded;
      if (t != null) {
        _threads = ((t['threads'] as List?) ?? const [])
            .whereType<Map>()
            .map((x) => _ThreadRow(
                  (x['phone'] ?? '').toString(),
                  (x['name'] ?? '').toString(),
                  (x['last'] ?? '').toString(),
                  (x['lastAt'] as num?)?.toInt() ?? 0,
                  (x['unread'] as num?)?.toInt() ?? 0,
                ))
            .toList();
      }
      // A failed groups fetch keeps the groups on screen, as for threads.
      if (g == null) {
        _groups ??= const [];
        return;
      }
      _groups = ((g['groups'] as List?) ?? const [])
          .whereType<Map>()
          .map((x) => _GroupRow(
                (x['id'] as num?)?.toInt() ?? 0,
                (x['title'] ?? 'Group').toString(),
                (x['last'] ?? '').toString(),
                (x['lastAt'] as num?)?.toInt() ?? 0,
                (x['unread'] as num?)?.toInt() ?? 0,
                (x['members'] as num?)?.toInt() ?? 0,
              ))
          .toList();
    });
  }

  Future<void> _newGroup() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ChatNewScreen(pickForGroup: true)));
    _load(quiet: true);
  }

  Future<void> _newChat() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ChatNewScreen()));
    _load(quiet: true);
  }

  Future<void> _openThread(_ThreadRow t) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ChatThreadScreen(phone: t.phone, name: t.name)));
    _load(quiet: true);
  }

  /// One button, two choices, like a chat app's new-chat button.
  Future<void> _start() async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Neon.surface,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              minTileHeight: 56,
              leading: Icon(Icons.person_rounded, color: Neon.violet),
              title: Text('New Chat',
                  style: TextStyle(color: Neon.textHi, fontWeight: FontWeight.w600)),
              subtitle: Text('Send a message to one person', style: TextStyle(color: Neon.textLo)),
              onTap: () => Navigator.of(c).pop('chat'),
            ),
            ListTile(
              minTileHeight: 56,
              leading: Icon(Icons.group_add_rounded, color: Neon.violet),
              title: Text('New Group',
                  style: TextStyle(color: Neon.textHi, fontWeight: FontWeight.w600)),
              subtitle: Text('A shared conversation for your team, family, or friends',
                  style: TextStyle(color: Neon.textLo)),
              onTap: () => Navigator.of(c).pop('group'),
            ),
          ]),
        ),
      ),
    );
    if (!mounted) return;
    if (pick == 'chat') await _newChat();
    if (pick == 'group') await _newGroup();
  }

  Future<void> _open(_GroupRow g) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ChatGroupScreen(groupId: g.id, title: g.title)));
    _load(quiet: true);
  }

  Future<void> _recordings() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const RecordedMeetingsScreen()));
    _load(quiet: true);
  }

  Future<void> _record() async {
    await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MeetingRecorderScreen()));
    _load(quiet: true);
  }

  /// "9:41 am", "Yesterday", "Mon", "5 Dec" (chat_bubble.dart).
  static String _when(int ms) => chatListTime(ms);

  /// CHATS TAB (owner, 2026-10-04): this screen is now a dock tab. As a
  /// tab it draws like Nearby (large title, no Scaffold, clear of the
  /// dock) with New chat beside the title; pushed, it keeps its app bar.
  bool _tab = false;

  @override
  Widget build(BuildContext context) {
    _tab = !(ModalRoute.of(context)?.canPop ?? false);
    if (_tab) {
      return Material(
        type: MaterialType.transparency,
        child: SafeArea(bottom: false, child: StateSwitch.of(_body())),
      );
    }
    return NeonScaffold(
      appBar: appleAppBar(context, 'Chats'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _start,
        icon: const Icon(Icons.edit_square),
        label: const Text('New Chat'),
      ),
      body: SafeArea(child: StateSwitch.of(_body())),
    );
  }

  Widget _body() {
    final groups = _groups;
    if (groups == null && _failed) {
      return NeonErrorState(
        // This is the Chats tab: it loads chats and groups together.
        message: "Unable to load your chats. Check your connection and try again.",
        onRetry: () {
          setState(() => _failed = false);
          _load();
        },
      );
    }
    if (groups == null) return const NeonLoader.page();
    final q = _query.trim().toLowerCase();
    bool hit(String a, String b) =>
        q.isEmpty || a.toLowerCase().contains(q) || b.toLowerCase().contains(q);
    final shownGroups = [for (final g in groups) if (hit(g.title, g.last)) g];
    final shownThreads = [for (final t in _threads) if (hit(t.name, t.last)) t];
    final searchable = groups.length + _threads.length >= _searchFrom;
    // The quiet style (apple_kit.dart), as on the You tab.
    return QuietSettings(child: RefreshIndicator(
      color: Neon.violet,
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
            16, _tab ? 18 : 8, 16, _tab ? Dock.clearance(context) : 120),
        children: [
          if (_tab)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Expanded(child: LargeTitle('Chats')),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: IconButton(
                  tooltip: 'New Chat',
                  onPressed: _start,
                  icon: Icon(Icons.edit_square, color: Neon.textHi, size: 24),
                ),
              ),
            ]),
          if (searchable) ...[
            AppleSearchField(
              hint: 'Search chats',
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 16),
          ],
          if (q.isEmpty) ...[
            _recordCard(),
            const SizedBox(height: 28),
          ],
          if (q.isEmpty || shownGroups.isNotEmpty) ...[
            _section('Groups'),
            if (groups.isEmpty)
              _emptyRow('No groups yet', 'New Group', _newGroup)
            else
              _grouped([for (final g in shownGroups) _groupTile(g)]),
            const SizedBox(height: 28),
          ],
          if (q.isEmpty || shownThreads.isNotEmpty) ...[
            _section('Chats'),
            if (_threads.isEmpty)
              _emptyRow('No conversations yet', 'New Chat', _newChat)
            else
              _grouped([for (final t in shownThreads) _threadTile(t)]),
          ],
          if (q.isNotEmpty && shownGroups.isEmpty && shownThreads.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 32),
              child: Text('No chats match \u201c${_query.trim()}\u201d',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Neon.textLo, fontSize: 14)),
            ),
        ],
      ),
    ));
  }

  /// A section's rows on one surface, divided like a chat list.
  Widget _grouped(List<Widget> rows) =>
      GroupedCard(dividerInset: 74, children: rows);

  // The same section label as the Hub and You tabs (it had its own
  // mixed-case style here, one swipe away from theirs), and a heading to
  // a screen reader.
  Widget _section(String title) => Semantics(header: true, child: GroupLabel(title));

  /// A quiet empty line with its one action (not a full-page empty state:
  /// the other section may be full).
  Widget _emptyRow(String text, String action, VoidCallback onTap) =>
      GroupedCard(children: [
        AppleRow(
          title: text,
          titleColor: Neon.textLo,
          trailing: Text(action,
              style: NeonType.manrope(15, FontWeight.w500)
                  .copyWith(color: Neon.violet)),
          onTap: onTap,
        ),
      ]);

  Widget _threadTile(_ThreadRow t) => _chatRow(
        avatar: ChatAvatar(name: t.name, radius: 22),
        title: t.name,
        preview: cleanPreview(t.last),
        at: t.lastAt,
        unread: t.unread,
        onTap: () => _openThread(t),
      );

  /// One chat-list row: avatar, name (bold only when unread), one muted
  /// line of the latest message, and the time with the unread count.
  Widget _chatRow({
    required Widget avatar,
    required String title,
    required String preview,
    required int at,
    required int unread,
    required VoidCallback onTap,
  }) {
    final isUnread = unread > 0;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            avatar,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                      child: Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NeonType.manrope(16,
                                  isUnread ? FontWeight.w700 : FontWeight.w500)
                              .copyWith(
                                  color: Neon.textHi, letterSpacing: -0.15)),
                    ),
                    const SizedBox(width: 8),
                    Text(_when(at),
                        style: TextStyle(
                            color: isUnread ? Neon.violet : Neon.textDim,
                            fontSize: 12,
                            fontWeight:
                                isUnread ? FontWeight.w600 : FontWeight.w400)),
                  ]),
                  const SizedBox(height: 3),
                  Row(children: [
                    Expanded(
                      child: Text(preview,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: isUnread ? Neon.textHi : Neon.textLo,
                              fontSize: 14)),
                    ),
                    if (isUnread) ...[
                      const SizedBox(width: 8),
                      ChatUnreadBadge(unread),
                    ],
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A row's preview: the server's own prefixes and separators removed.
  static String cleanPreview(String s) => cleanMessageText(s)
      .replaceAll(RegExp(r'\s+\|\s+'), ' · ')
      .replaceAll('\n', ' ');

  /// RECORD A MEETING (2026-12-18): one quiet row. The row opens the
  /// recordings; the small pill starts a new one.
  Widget _recordCard() => GroupedCard(children: [
        AppleRow(
          leading: Icon(Icons.mic_none_rounded, color: Neon.textLo, size: 22),
          title: 'Record a Meeting',
          value: _recorded == 0 ? null : '$_recorded saved',
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Semantics(
              button: true,
              label: 'Start Recording',
              excludeSemantics: true,
              child: Material(
                color: Colors.transparent,
                shape: StadiumBorder(side: BorderSide(color: Neon.lineBright)),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: _record,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                            color: Neon.error, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 6),
                      Text('Record',
                          style: NeonType.manrope(14, FontWeight.w500)
                              .copyWith(color: Neon.textHi)),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
          onTap: _recordings,
        ),
      ]);

  Widget _groupTile(_GroupRow g) => _chatRow(
        avatar: const ChatAvatar(icon: Icons.groups_outlined, radius: 22),
        title: g.title,
        preview: g.last.isEmpty
            ? '${g.members} member${g.members == 1 ? '' : 's'}'
            : cleanPreview(g.last),
        at: g.lastAt,
        unread: g.unread,
        onTap: () => _open(g),
      );
}
