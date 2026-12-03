import '../../features/wallet/reward_popup.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/neon_tokens.dart';
import '../../design/motion.dart';
import '../../design/neon_widgets.dart';
import '../../widgets/glow_cta.dart';
import '../../services/api_service.dart';
import '../../services/assistant_identity.dart';
import '../../services/auth_service.dart';
import '../../services/persona.dart';
import '../../features/home/get_started_card.dart';
import '../../shell/home_shell.dart';
import '../splash_screen.dart';
import 'permissions_screen.dart';
import '../../services/funnel.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  NAME YOUR ASSISTANT — the last step of registration.
///
///  The product has no fixed persona: the user names their assistant, and
///  that name is what every screen shows and what the voice answers to.
///  This step runs ONCE — after sign-up (or the first sign-in of an
///  account that never picked a name) — and can be skipped; the name is
///  editable any time in Settings.
/// ─────────────────────────────────────────────────────────────────────────

/// Decides once whether the naming step is needed, then shows either the
/// setup screen or the home shell. Never blocks the app: any doubt
/// (offline, server hiccup) falls through to home.
class AssistantSetupGate extends StatefulWidget {
  const AssistantSetupGate({super.key});

  @override
  State<AssistantSetupGate> createState() => _AssistantSetupGateState();
}

class _AssistantSetupGateState extends State<AssistantSetupGate> {
  static const _doneKey = 'assistant_named_v1';
  bool? _needed;

  /// Permission gate: false until the MICROPHONE is granted or the user
  /// chose to type (see permissions_screen.dart). Checked on every launch,
  /// so revoking it brings the step back.
  bool _permsOk = false;

  // THREE STEPS, THEN HOME (owner, 2026-12-02: a quicker first minute).
  // "What do you do?", the welcome screen and the four-slide guide used to
  // follow; the profession is now a row on Home's Get Started card, and a
  // new account is greeted there by its welcome gift and a first task.

  @override
  void initState() {
    super.initState();
    _check();
  }

  // AN OFFLINE FIRST LAUNCH ASKS AGAIN (product audit 2026-11-21): when the
  // profile could not be read, naming and the profession were skipped
  // silently and the user met an assistant called "Assistant" until some
  // later launch. Now the gate re-checks every 30 s, a few times, and shows
  // the steps as soon as the server answers.
  Timer? _recheck;
  int _rechecks = 0;

  @override
  void dispose() {
    _recheck?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    bool needed = false;
    bool unknown = false;
    try {
      final prefs = await SharedPreferences.getInstance();
      // The cached session may predate the persona field — ask the server
      // before concluding it was never chosen. Offline → don't block.
      Map<String, dynamic>? p;
      if (!Persona.isChosen) {
        p = await ApiService.getJson('/profile/full');
        final server = ((p?['user'] as Map?)?['persona'] as String?) ?? '';
        // Never asked here any more: an account without a profession is
        // offered it on Home (Get Started).
        if (server.isNotEmpty) AuthService.instance.applyPersona(server);
      }
      if (prefs.getBool(_doneKey) == true) {
        needed = false;
      } else {
        p ??= await ApiService.getJson('/profile/full');
        unknown = p == null;
        if (p != null) {
          final n =
              (((p['assistant'] as Map?)?['name'] as String?) ?? '').trim();
          // 'Hari' was the old hardcoded default — accounts still carrying
          // it never actually chose a name, so they get the step once too.
          needed = n.isEmpty || n == 'Assistant' || n == 'Hari';
          if (!needed) {
            await prefs.setBool(_doneKey, true);
            await AssistantIdentity.set(n);
          }
        }
      }
    } catch (_) {}
    final permsOk = await allRequiredPermissionsGranted();
    _recheck?.cancel();
    if (unknown && _rechecks < 6 && mounted) {
      _rechecks++;
      _recheck = Timer(const Duration(seconds: 30), () {
        if (mounted && _needed != true) _check();
      });
    }
    if (mounted) {
      setState(() {
        _needed = needed;
        _permsOk = permsOk;
      });
    }
  }

  Future<void> _markDone() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_doneKey, true);
    } catch (_) {}
    // A new account: Home offers it a first task.
    await GetStarted.markFresh();
    if (mounted) setState(() => _needed = false);
  }

  @override
  Widget build(BuildContext context) {
    return switch (_needed) {
      null => const SplashScreen(),
      true => AssistantSetupScreen(onDone: _markDone),
      false => !_permsOk
          ? PermissionsScreen(onDone: () => setState(() => _permsOk = true))
          : const RewardWatcher(child: HomeShell()),
    };
  }
}

class AssistantSetupScreen extends StatefulWidget {
  const AssistantSetupScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<AssistantSetupScreen> createState() => _AssistantSetupScreenState();
}

class _AssistantSetupScreenState extends State<AssistantSetupScreen> {
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  static const _suggestions = ['Aira', 'Aarav', 'Zara', 'Dev', 'Ira', 'Nova'];

  /// The assistant greets and speaks in this language from the very first
  /// conversation, until the user asks it to switch (by voice).
  String _language = 'English';
  static const _languages = [
    ('English', 'English'),
    ('Kannada', 'ಕನ್ನಡ'),
    ('Hindi', 'हिन्दी'),
    ('Tamil', 'தமிழ்'),
    ('Telugu', 'తెలుగు'),
    ('Malayalam', 'മലയാളം'),
  ];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final n = _name.text.trim();
    if (n.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ApiService.sendJson('/profile/assistant',
        method: 'PUT', body: {'name': n});
    if (r == null || r['rejected'] == true) {
      if (mounted) {
        setState(() {
          _busy = false;
          // A name refused because it does not match the voice comes with
          // its own sentence saying what to change; only a real network
          // failure gets the generic line.
          _error = (r?['message'] as String?) ??
              "Unable to save the name. Check your connection and try again.";
        });
      }
      return;
    }
    // The chosen language pins every reply server-side (greeting included)
    // until the user asks the assistant to switch. Failure is non-fatal —
    // the assistant simply starts in its default English.
    await ApiService.sendJson('/profile/details',
        method: 'PUT', body: {'preferred_language': _language});
    await AssistantIdentity.set(n);
    HapticFeedback.lightImpact();
    Funnel.step('assistant_named');
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final n = _name.text.trim();

    // Under Home's sky, with the lit mark and one lit action
    // (2026-09-30).
    return NeonScaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandMark(),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Name Your Assistant',
                    style: GoogleFonts.interTight(
                      fontSize: NeonType.title2,
                      fontWeight: FontWeight.w700,
                      color: Neon.textHi,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'This is who you will be talking to.',
                    style: TextStyle(
                        color: Neon.textLo,
                        fontSize: NeonType.callout,
                        height: 1.45),
                  ),
                  const SizedBox(height: 26),
                  TextField(
                    controller: _name,
                    autofocus: true,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 30,
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => _save(),
                    decoration: const InputDecoration(
                      labelText: 'Assistant Name',
                      hintText: 'e.g. Aira',
                      counterText: '',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in _suggestions)
                        ActionChip(
                          label: Text(s),
                          onPressed: () {
                            _name.text = s;
                            _name.selection =
                                TextSelection.collapsed(offset: s.length);
                            setState(() {});
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Language',
                    style: TextStyle(
                        color: Neon.textHi,
                        fontSize: NeonType.callout,
                        fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (id, native) in _languages)
                        ChoiceChip(
                          label: Text(id == native ? id : '$native  $id'),
                          selected: _language == id,
                          // The theme's chip: lit rim when chosen.
                          labelStyle: TextStyle(
                              fontWeight: _language == id
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color:
                                  _language == id ? Neon.textHi : Neon.textLo),
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _language = id),
                        ),
                    ],
                  ),
                  // A quiet preview so the choice feels real before saving.
                  // Collapse (2026-09-30): the app's expand, on Motion
                  // tokens (a raw 180 ms AnimatedSize). The preview is
                  // the assistant speaking: the cyan of a suggestion.
                  Collapse(
                    open: n.isNotEmpty,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20),
                      child: GlowCard(
                        tone: NeonTone.tip,
                        halo: 0.35,
                        rimWidth: 1.4,
                        radius: Neon.rMd,
                        padding: const EdgeInsets.all(Neon.s3),
                        child: Row(
                          children: [
                            Icon(Icons.graphic_eq_rounded,
                                color: Neon.textHi, size: 19),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '“Hello, I am $n. What can I do for you?”',
                                style: TextStyle(
                                    color: Neon.textLo,
                                    fontSize: NeonType.body,
                                    fontStyle: FontStyle.italic,
                                    height: 1.35),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!,
                        style: TextStyle(
                            color: Neon.errorInk, fontSize: NeonType.footnote)),
                  ],
                  const SizedBox(height: 24),
                  GlowCta(
                    label: 'Continue',
                    busy: _busy,
                    busyLabel: 'Saving',
                    onPressed: n.isEmpty ? null : _save,
                  ),
                  const SizedBox(height: 8),
                  // No skip: an unnamed assistant renders as "Assistant"
                  // everywhere and reads broken. Naming is mandatory —
                  // renaming later by voice stays free.
                  Text(
                    'You can change the name and the language later.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Neon.textLo, fontSize: NeonType.caption),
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
