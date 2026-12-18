import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/apple_kit.dart';
import '../design/motion.dart';
import '../design/neon_tokens.dart';
import '../design/neon_widgets.dart';
import '../services/api_service.dart';
import '../services/app_feedback.dart';

/// One remembered line (backend GET /profile/memories).
class _Memory {
  _Memory(this.id, this.fact, this.kind, this.at, this.faded, {this.unconfirmed = false, this.source});
  final int id;
  final String fact;
  final String kind; // preference | goal | semantic
  final DateTime? at;

  /// Still recalled when asked, no longer in every answer.
  final bool faded;

  /// SEC-H4 (server, 2026-12-17): someone else's words (a notification);
  /// the server checks with the owner before acting on it until confirmed.
  final bool unconfirmed;

  /// Where it came from ('notification', …); null for the owner's own.
  final String? source;

  _Memory confirmed() => _Memory(id, fact, kind, at, faded, source: source);
}

/// The label an unconfirmed memory carries in the list.
@visibleForTesting
String unconfirmedLabel(String? source) =>
    source == 'notification' ? 'Unconfirmed · from a notification' : 'Unconfirmed';

/// A standing rule (backend GET /profile/instructions).
class _Rule {
  _Rule(this.id, this.text);
  final int id;
  final String text;
}

/// ─────────────────────────────────────────────────────────────────────────
///  WHAT I REMEMBER (2026-10-19, owner: "a section for memory … see and
///  review the information that the agent knows about the user"). The
///  same lines the assistant is given about the user, grouped as it uses
///  them — how they like things done, their goals, facts about them — and
///  the standing rules. Any one can be removed; the assistant stops using
///  it at once.
/// ─────────────────────────────────────────────────────────────────────────
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key, this.getJson, this.postJson});

  /// Test seams; the app uses [ApiService].
  final Future<Map<String, dynamic>?> Function(String path)? getJson;
  final Future<Map<String, dynamic>?> Function(String path, Object body)? postJson;

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  List<_Memory> _memories = const [];
  List<_Rule> _rules = const [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    final get = widget.getJson ?? (p) => ApiService.getJson(p, timeout: const Duration(seconds: 15));
    final results = await Future.wait([
      get('/profile/memories'),
      get('/profile/instructions'),
    ]);
    if (!mounted) return;
    final m = results[0];
    final r = results[1];
    setState(() {
      _loading = false;
      _failed = m == null;
      _memories = [
        for (final e in (m?['memories'] as List? ?? const []))
          if (e is Map && e['fact'] is String && (e['fact'] as String).trim().isNotEmpty)
            _Memory(
              (e['id'] as num?)?.toInt() ?? 0,
              (e['fact'] as String).trim(),
              e['kind'] as String? ?? 'semantic',
              _date(e['createdAt']),
              e['faded'] == true,
              unconfirmed: e['unconfirmed'] == true,
              source: e['source'] is String ? e['source'] as String : null,
            ),
      ];
      _rules = [
        for (final e in (r?['instructions'] as List? ?? const []))
          if (e is Map && e['instruction'] is String)
            _Rule((e['id'] as num?)?.toInt() ?? 0, (e['instruction'] as String).trim()),
      ];
    });
  }

  static DateTime? _date(Object? v) {
    if (v is num) return DateTime.fromMillisecondsSinceEpoch(v < 1e12 ? (v * 1000).toInt() : v.toInt());
    if (v is String) {
      final n = num.tryParse(v);
      if (n != null) return _date(n);
      return DateTime.tryParse(v)?.toLocal();
    }
    return null;
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  static String _when(DateTime? d) {
    if (d == null) return '';
    final now = DateTime.now();
    final day = '${d.day} ${_months[d.month - 1]}';
    return d.year == now.year ? 'Learned $day' : 'Learned $day ${d.year}';
  }

  Future<bool> _confirm(String what) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forget This Item'),
        content: Text('"$what"\n\nYour assistant will no longer use this. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Forget', style: TextStyle(color: Neon.errorInk))),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _forget(_Memory m) async {
    if (!await _confirm(m.fact)) return;
    HapticFeedback.lightImpact();
    final before = _memories;
    setState(() => _memories = [for (final x in _memories) if (x.id != m.id) x]);
    final r = await ApiService.deleteJson('/profile/memories/${m.id}');
    if (!mounted) return;
    if (r == null) {
      setState(() => _memories = before);
      AppFeedback.show("Unable to remove the item. Check your connection.",
          context: context, tone: FeedbackTone.error);
    } else {
      AppFeedback.show('Memory removed.', context: context, tone: FeedbackTone.success);
    }
  }

  /// CONFIRM (SEC-H4): the owner says an unconfirmed fact is true; it
  /// becomes theirs (POST /profile/memories/:id/confirm) and the row loses
  /// its label.
  Future<void> _confirmFact(_Memory m) async {
    HapticFeedback.selectionClick();
    final post = widget.postJson ?? (p, b) => ApiService.postJson(p, b);
    final r = await post('/profile/memories/${m.id}/confirm', const {});
    if (!mounted) return;
    if (r == null || r['ok'] != true) {
      AppFeedback.show('Unable to confirm the item. Check your connection.',
          context: context, tone: FeedbackTone.error);
      return;
    }
    setState(() => _memories = [for (final x in _memories) x.id == m.id ? x.confirmed() : x]);
    AppFeedback.show('Confirmed. Your assistant will treat this as yours.',
        context: context, tone: FeedbackTone.success);
  }

  Future<void> _removeRule(_Rule rule) async {
    if (!await _confirm(rule.text)) return;
    HapticFeedback.lightImpact();
    final before = _rules;
    setState(() => _rules = [for (final x in _rules) if (x.id != rule.id) x]);
    final r = await ApiService.deleteJson('/profile/instructions/${rule.id}');
    if (!mounted) return;
    if (r == null) {
      setState(() => _rules = before);
      AppFeedback.show("Unable to remove the rule. Check your connection.",
          context: context, tone: FeedbackTone.error);
    } else {
      AppFeedback.show('Rule removed.', context: context, tone: FeedbackTone.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeonScaffold(
      appBar: appleAppBar(context, 'Memory'),
      body: SafeArea(
        top: false,
        child: _loading
            ? const NeonLoader.page(semanticLabel: 'Loading your memory')
            : _failed
                ? NeonErrorState(message: "Unable to load your memory.", onRetry: _load)
                : RefreshIndicator(onRefresh: _load, child: _list()),
      ),
    );
  }

  Widget _list() {
    final prefs = _memories.where((m) => m.kind == 'preference').toList();
    final goals = _memories.where((m) => m.kind == 'goal').toList();
    final facts = _memories.where((m) => m.kind != 'preference' && m.kind != 'goal').toList();
    final total = _memories.length + _rules.length;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
          child: Text(
            total == 0
                ? 'Nothing stored yet. Tell your assistant about yourself — for example "I am vegetarian" or '
                    '"Remember that my sister lives in Pune" — and it will appear here.'
                : 'What your assistant has learned about you from your conversations. '
                    'Tap an item to remove it. To add or correct a detail, tell your assistant.'
                    '${_memories.any((m) => m.unconfirmed) ? ' Unconfirmed items came from messages other people sent; '
                        'your assistant checks with you before acting on them. Tap Confirm if one is right.' : ''}',
            style: TextStyle(color: Neon.textLo, fontSize: 14, height: 1.4),
          ),
        ),
        if (total == 0)
          const NeonEmptyState(
            icon: Icons.psychology_alt_rounded,
            title: 'No Memories Recorded',
          ),
        _group('Your Preferences', Icons.tune_rounded, AppleColors.purple, prefs),
        _group('Your Goals', Icons.flag_rounded, AppleColors.green, goals),
        _group('About You', Icons.person_rounded, AppleColors.blue, facts),
        if (_rules.isNotEmpty) ...[
          const GroupLabel('Standing Rules'),
          GroupedCard(
            dividerInset: 60,
            children: [
              for (final r in _rules)
                AppleRow(
                  leading: IconTile(Icons.rule_rounded, AppleColors.orange),
                  title: r.text,
                  titleMaxLines: 4,
                  trailing: Icon(Icons.close_rounded, color: Neon.textDim, size: 18),
                  onTap: () => _removeRule(r),
                ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ],
    );
  }

  Widget _group(String label, IconData icon, Color tint, List<_Memory> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupLabel('$label · ${items.length}'),
        GroupedCard(
          dividerInset: 60,
          children: [
            for (final m in items)
              AppleRow(
                leading: IconTile(icon, tint),
                title: m.fact,
                titleMaxLines: 4,
                subtitle: [
                  if (m.unconfirmed) unconfirmedLabel(m.source),
                  _when(m.at),
                  if (m.faded) 'Not used recently',
                ].where((s) => s.isNotEmpty).join(' · '),
                trailing: m.unconfirmed
                    ? Row(mainAxisSize: MainAxisSize.min, children: [
                        TextButton(onPressed: () => _confirmFact(m), child: const Text('Confirm')),
                        Icon(Icons.close_rounded, color: Neon.textDim, size: 18),
                      ])
                    : Icon(Icons.close_rounded, color: Neon.textDim, size: 18),
                onTap: () => _forget(m),
              ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
