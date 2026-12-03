import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart' show openAppSettings;
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../screens/auth/permissions_screen.dart';
import '../../screens/auth/profession_screen.dart';
import '../../services/app_feedback.dart';
import '../../services/assistant_identity.dart';
import '../../services/contacts_consent.dart';
import '../../services/persona.dart';
import '../assistant/state/assistant_engine.dart';
import '../../services/funnel.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  GET STARTED — the first minute, on Home (owner, 2026-12-02).
///
///  Registration is three steps now (sign in, name and language,
///  microphone). What it used to ask up front lives here instead, each as
///  one tap at the moment it is useful, and the first row has the
///  assistant do one real thing for a new user straight away:
///
///    reminder    "Set Your First Reminder" — the assistant asks what and when
///    calling     Contacts and Phone, so "Call Alan" works
///    profession  what the user does, which shapes their workspace
///
///  A row disappears when it is done; the card disappears when nothing is
///  left, or when the user closes it. It never blocks anything.
/// ─────────────────────────────────────────────────────────────────────────
class GetStarted {
  static const dismissedKey = 'get_started_dismissed_v1';
  static const reminderDoneKey = 'get_started_reminder_done_v1';

  /// Set by the registration gate for an account that has just been
  /// created on this phone: only those are offered the first reminder.
  static const freshKey = 'get_started_fresh_v1';

  static const reminderAsk = 'I want to set my first reminder. Ask me what I '
      'should be reminded of, and when.';

  /// Marks this install as a new account's (called once, by the gate).
  static Future<void> markFresh() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(freshKey, true);
    } catch (_) {}
  }

  /// The rows still to show, in order. Pure, so it can be tested.
  static List<String> steps({
    required bool fresh,
    required bool reminderDone,
    required bool callingGranted,
    required bool professionChosen,
  }) =>
      [
        if (fresh && !reminderDone) 'reminder',
        if (!callingGranted) 'calling',
        if (!professionChosen) 'profession',
      ];
}

class GetStartedCard extends StatefulWidget {
  const GetStartedCard({
    super.key,
    this.callingGranted = callingPermissionsGranted,
    this.requestCalling = requestCallingPermissions,
    this.ask,
  });

  /// Seams for tests: the permission plugin and the voice engine are not
  /// available there.
  final Future<bool> Function() callingGranted;
  final Future<String> Function() requestCalling;
  final Future<void> Function(String text)? ask;

  @override
  State<GetStartedCard> createState() => _GetStartedCardState();
}

class _GetStartedCardState extends State<GetStartedCard>
    with WidgetsBindingObserver {
  bool _loaded = false;
  bool _dismissed = false;
  bool _fresh = false;
  bool _reminderDone = false;
  bool _calling = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Persona.notifier.addListener(_changed);
    AssistantIdentity.notifier.addListener(_changed);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Persona.notifier.removeListener(_changed);
    AssistantIdentity.notifier.removeListener(_changed);
    super.dispose();
  }

  /// Back from Android's Settings: a permission allowed there counts.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _loaded && !_dismissed) _load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    var dismissed = false, fresh = false, reminderDone = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      dismissed = prefs.getBool(GetStarted.dismissedKey) == true;
      fresh = prefs.getBool(GetStarted.freshKey) == true;
      reminderDone = prefs.getBool(GetStarted.reminderDoneKey) == true;
    } catch (_) {}
    final calling = dismissed ? true : await widget.callingGranted();
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _dismissed = dismissed;
      _fresh = fresh;
      _reminderDone = reminderDone;
      _calling = calling;
    });
  }

  Future<void> _set(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, true);
    } catch (_) {}
  }

  Future<void> _reminder() async {
    setState(() => _reminderDone = true);
    await _set(GetStarted.reminderDoneKey);
    final ask = widget.ask ?? AssistantEngine.instance.askAssistant;
    try {
      await ask(GetStarted.reminderAsk);
    } catch (_) {
      AppFeedback.toast('Unable to reach your assistant. Tap the microphone '
          'and say "Remind me" to try again.');
    }
  }

  Future<void> _allowCalling() async {
    // The disclosure comes BEFORE Android's Contacts prompt. Either answer
    // continues: declining only keeps contact search on the phone.
    await ContactsConsent.ask(context, assistantName: AssistantIdentity.name);
    if (!mounted) return;
    final r = await widget.requestCalling();
    if (!mounted) return;
    if (r == 'granted') {
      Funnel.step('calling_allowed');
      setState(() => _calling = true);
    } else if (r == 'blocked') {
      AppFeedback.toast('Contacts or Phone is blocked by Android. Allow it '
          'under Permissions in Settings.');
      await openAppSettings();
    }
  }

  void _profession() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) =>
          ProfessionScreen(onDone: () => Navigator.of(ctx).pop()),
    ));
  }

  Future<void> _dismiss() async {
    setState(() => _dismissed = true);
    await _set(GetStarted.dismissedKey);
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded || _dismissed) return const SizedBox.shrink();
    final steps = GetStarted.steps(
      fresh: _fresh,
      reminderDone: _reminderDone,
      callingGranted: _calling,
      professionChosen: Persona.isChosen,
    );
    if (steps.isEmpty) return const SizedBox.shrink();
    final name = AssistantIdentity.name;
    final chevron =
        Icon(Icons.chevron_right_rounded, size: 20, color: Neon.textDim);
    return Padding(
      padding: const EdgeInsets.only(bottom: Neon.s5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: GroupLabel('Get Started With $name')),
              IconButton(
                tooltip: 'Close',
                visualDensity: VisualDensity.compact,
                onPressed: _dismiss,
                icon: Icon(Icons.close_rounded, size: 18, color: Neon.textDim),
              ),
            ],
          ),
          GroupedCard(
            dividerInset: 60,
            children: [
              for (final s in steps)
                switch (s) {
                  'reminder' => AppleRow(
                      leading: IconTile(Icons.alarm_rounded, Neon.violet),
                      title: 'Set Your First Reminder',
                      subtitle: '$name asks what and when, then reminds you',
                      trailing: chevron,
                      onTap: _reminder,
                    ),
                  'calling' => AppleRow(
                      leading: IconTile(Icons.call_rounded, Neon.violet),
                      title: 'Let $name Place Calls',
                      subtitle: 'Allow Contacts and Phone, so "Call Alan" works',
                      trailing: chevron,
                      onTap: _allowCalling,
                    ),
                  _ => AppleRow(
                      leading: IconTile(Icons.work_outline_rounded, Neon.violet),
                      title: 'Tell $name What You Do',
                      subtitle: 'Sets up the right workspace for your work',
                      trailing: chevron,
                      onTap: _profession,
                    ),
                },
            ],
          ),
        ],
      ),
    );
  }
}
