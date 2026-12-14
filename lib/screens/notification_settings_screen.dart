import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../design/apple_kit.dart';
import '../design/neon_tokens.dart';
import '../design/neon_widgets.dart';
import '../services/api_service.dart';
import '../services/app_feedback.dart';

/// One optional kind of notification the user can switch.
class NotifyTopic {
  const NotifyTopic({required this.id, required this.title, required this.detail, required this.on});
  final String id;
  final String title;
  final String detail;
  final bool on;

  NotifyTopic withOn(bool v) => NotifyTopic(id: id, title: title, detail: detail, on: v);

  static NotifyTopic? fromJson(Object? v) {
    if (v is! Map || v['id'] == null || v['title'] == null) return null;
    return NotifyTopic(id: '${v['id']}', title: '${v['title']}', detail: '${v['detail'] ?? ''}', on: v['on'] != false);
  }

  static List<NotifyTopic> listOf(Map<String, dynamic>? j) {
    final v = j?['topics'];
    return [for (final x in (v is List ? v : const [])) fromJson(x)].whereType<NotifyTopic>().toList();
  }
}

/// NOTIFICATIONS (2026-12-14): which optional notifications arrive — the
/// morning brief, meeting briefs, the weekly report, suggestions, dates and
/// offers (GET/PUT /profile/notifications). Reminders, messages and calls
/// always arrive; the phone's own settings can still silence the app.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key, this.load, this.save});

  /// Test seams.
  final Future<Map<String, dynamic>?> Function()? load;
  final Future<Map<String, dynamic>?> Function(String id, bool on)? save;

  @override
  State<NotificationSettingsScreen> createState() => _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen> {
  List<NotifyTopic>? _topics;
  String _always = '';
  bool _failed = false;
  final Set<String> _saving = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final j = await (widget.load ?? () => ApiService.getJson('/profile/notifications'))();
    if (!mounted) return;
    final topics = NotifyTopic.listOf(j);
    setState(() {
      if (j == null || topics.isEmpty) {
        _failed = _topics == null;
      } else {
        _topics = topics;
        _always = '${j['always'] ?? ''}';
      }
    });
  }

  Future<void> _set(NotifyTopic t, bool on) async {
    HapticFeedback.selectionClick();
    final before = _topics!;
    setState(() {
      _saving.add(t.id);
      _topics = [for (final x in before) x.id == t.id ? x.withOn(on) : x];
    });
    final r = await (widget.save ??
        (id, v) => ApiService.sendJson('/profile/notifications', method: 'PUT', body: {'id': id, 'on': v}))(t.id, on);
    if (!mounted) return;
    final saved = NotifyTopic.listOf(r);
    setState(() {
      _saving.remove(t.id);
      if (saved.isNotEmpty) {
        _topics = saved;
      } else {
        _topics = [for (final x in _topics!) x.id == t.id ? x.withOn(!on) : x];
      }
    });
    if (saved.isEmpty) {
      AppFeedback.show('Unable to save the setting. Check your connection and try again.',
          context: context, tone: FeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topics = _topics;
    return NeonScaffold(
      appBar: appleAppBar(context, 'Notifications'),
      body: topics == null
          ? (_failed
              ? NeonErrorState(message: 'Unable to Load Your Notification Settings', onRetry: _load)
              : const Center(child: NeonLoader.inline(size: 28, semanticLabel: 'Loading')))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
                children: [
                  const GroupLabel('Send Me'),
                  GroupedCard(children: [
                    for (final t in topics)
                      AppleRow(
                        title: t.title,
                        subtitle: t.detail.isEmpty ? null : t.detail,
                        trailing: Switch(
                          value: t.on,
                          onChanged: _saving.contains(t.id) ? null : (v) => _set(t, v),
                        ),
                      ),
                  ]),
                  if (_always.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(_always, style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.4)),
                    ),
                  ],
                  const SizedBox(height: 22),
                  GroupedCard(children: [
                    AppleRow(
                      title: 'Phone Notification Settings',
                      subtitle: 'Sounds, banners and whether this app may notify at all',
                      trailing: Icon(Icons.open_in_new_rounded, size: 18, color: Neon.textDim),
                      onTap: () => openAppSettings(),
                    ),
                  ]),
                ],
              ),
            ),
    );
  }
}
