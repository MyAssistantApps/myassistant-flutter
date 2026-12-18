import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/store_build.dart';
import '../design/motion.dart';

import '../design/apple_kit.dart';
import '../services/app_feedback.dart';
import '../services/overlay_bridge.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  OVER OTHER APPS (2026-10-19, owner): the two switches on the You tab.
///
///  • Notification pop-ups — every new notification is sorted by the
///    assistant: a message gets a pop-up that listens for the reply and
///    sends it after 3 seconds; something worth seeing gets a short pop-up;
///    a lasting fact goes to Memory. Needs Notification access and
///    "Display over other apps", which Android only grants on its own pages.
///  • Floating mic — the orb over other apps; a tap opens a conversation.
///
///  A switch shows on only when Android has granted what it needs, so the
///  page never claims something that is not working. Coming back from
///  Android's page refreshes it.
/// ─────────────────────────────────────────────────────────────────────────
class OverlaySection extends StatefulWidget {
  const OverlaySection(
      {super.key, this.label = 'Over Other Apps', this.leading = const []});

  /// The group's label: "Notifications" on the You tab, where the card
  /// also holds the Notifications row ([leading]).
  final String label;
  final List<Widget> leading;

  @override
  State<OverlaySection> createState() => _OverlaySectionState();
}

class _OverlaySectionState extends State<OverlaySection> with WidgetsBindingObserver {
  OverlayStatus _s = const OverlayStatus();

  /// What the owner was turning on when they went to Android's page.
  String? _wanted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh(finish: true));
  }

  Future<void> _refresh({bool finish = false}) async {
    var s = await OverlayBridge.status();
    // Back from Android's page: finish what they began ONLY when Android
    // granted everything it needs. Otherwise it stays off and no page
    // opens again by itself — the next step is the owner's tap
    // (owner, 2026-10-20: nothing on unless the user said).
    if (finish && _wanted != null) {
      final w = _wanted;
      _wanted = null;
      if (w == 'replies' && s.overlay && s.notifications) await OverlayBridge.setReplies(true);
      if (w == 'bubble' && s.overlay) await OverlayBridge.setBubble(true);
      s = await OverlayBridge.status();
    }
    if (mounted) setState(() => _s = s);
  }

  Future<void> _setReplies(bool on, {OverlayStatus? status}) async {
    HapticFeedback.selectionClick();
    final s = status ?? _s;
    // The notification reader is not in the Google Play version (2026-11-28).
    if (on && kPlayStoreBuild) {
      _say('Replying to notifications is not available in this version of the app.');
      return;
    }
    if (on && !s.overlay) {
      _wanted = 'replies';
      _say('Allow "Display over other apps" for MyAssistant, then return to the app.');
      await OverlayBridge.openOverlaySettings();
      return;
    }
    if (on && !s.notifications) {
      // Android 13+ shows "Restricted setting" for an app installed outside
      // the Play Store until it is allowed on the app's info page — every
      // tester's case (measured on the owner's phone, 2026-10-19).
      final pick = await showAppDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Allow Notification Access'),
          content: const Text(
            'On the next screen, please enable Notification access for MyAssistant.\n\n'
            'If Android displays "Restricted setting", open App info, tap ⋮ at the top right, '
            'select "Allow restricted settings", then return and enable this option again.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'info'), child: const Text('Open App Info')),
            TextButton(onPressed: () => Navigator.pop(ctx, 'access'), child: const Text('Continue')),
          ],
        ),
      );
      if (pick == null) return;
      _wanted = 'replies';
      if (pick == 'info') {
        await openAppSettings();
      } else {
        await OverlayBridge.openNotificationAccess();
      }
      return;
    }
    await OverlayBridge.setReplies(on);
    await _refresh();
  }

  Future<void> _setBubble(bool on, {OverlayStatus? status}) async {
    HapticFeedback.selectionClick();
    final s = status ?? _s;
    if (on && !s.overlay) {
      _wanted = 'bubble';
      _say('Allow "Display over other apps" for MyAssistant, then return to the app.');
      await OverlayBridge.openOverlaySettings();
      return;
    }
    await OverlayBridge.setBubble(on);
    await _refresh();
  }

  void _say(String text) {
    if (mounted) AppFeedback.show(text, context: context);
  }

  @override
  Widget build(BuildContext context) {
    final repliesOn = _s.replies && _s.overlay && _s.notifications;
    final bubbleOn = _s.bubble && _s.overlay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupLabel(widget.label),
        GroupedCard(
          dividerInset: 60,
          children: [
            ...widget.leading,
            AppleRow(
              leading: IconTile(Icons.notifications_active_outlined, AppleColors.orange),
              title: 'Notification Pop-Ups',
              subtitle: 'Reply to messages by voice. Codes never leave the phone.',
              trailing: Switch(value: repliesOn, onChanged: (v) => _setReplies(v)),
            ),
            AppleRow(
              leading: IconTile(Icons.mic_none_rounded, AppleColors.orange),
              title: 'Floating Microphone',
              subtitle: 'Tap the orb over any app to speak',
              trailing: Switch(value: bubbleOn, onChanged: (v) => _setBubble(v)),
            ),
          ],
        ),
        const SizedBox(height: 28),
      ],
    );
  }
}
