import 'notification_settings_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ai/config.dart';
import '../ai/hd_voice.dart';
import '../ai/live_voice.dart';
import '../design/accent_controller.dart';
import '../features/home/home_memory.dart';
import '../design/apple_kit.dart';
import '../design/motion.dart' show showAppSheet;
import '../design/dock_metrics.dart';
import '../design/neon_tokens.dart';
import '../design/neon_widgets.dart';
import '../design/theme_controller.dart';
import '../services/voice_choice.dart';
import '../services/api_service.dart';
import '../services/assistant_identity.dart';
import '../features/assistant/state/assistant_engine.dart';
import 'account_section.dart';
import 'help_feedback_sheet.dart';
import '../features/wallet/wallet_screen.dart';
import 'app_lock_section.dart';
import 'theme_colour_screen.dart';
import 'voice_picker_screen.dart';
import 'avatar_identity_screen.dart';
import 'memory_screen.dart';
import 'overlay_section.dart';
import '../services/app_feedback.dart';
import '../services/app_update_service.dart';
import '../features/widgets/widget_picker.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  ASSISTANT SETTINGS — how the assistant sounds and looks, plus the
///  user's standing rules.
///
///  The name: tap the top card to type one, or just say "your name is Aira
///  from now on" (owner, 2026-11-22). Everything else on this page saves
///  the moment it's tapped; there is no Save button to forget.
/// ─────────────────────────────────────────────────────────────────────────
class AssistantSettingsScreen extends StatefulWidget {
  const AssistantSettingsScreen({super.key});

  @override
  State<AssistantSettingsScreen> createState() =>
      _AssistantSettingsScreenState();
}

class _AssistantSettingsScreenState extends State<AssistantSettingsScreen> {
  String _voice = 'gleam';
  List<dynamic> _rules = [];
  final _newRule = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _newRule.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await LiveVoicePrefs.load();
    // Side by side, not one after another: the tab opened on sequential
    // round-trips.
    final results = await Future.wait([
      ApiService.getJson('/profile/full'),
      ApiService.getJson('/profile/instructions'),
    ]);
    final p = results[0];
    final r = results[1];
    if (!mounted) return;
    setState(() {
      _loading = false;
      final a = (p?['assistant'] as Map?) ?? {};
      final offered = AiConfigStore.instance.current.live.voices
          .map((v) => v.toLowerCase())
          .toSet();
      final chosen = LiveVoicePrefs.chosenVoice?.trim().toLowerCase();
      final profileVoice = (a['voice'] as String?)?.trim().toLowerCase();
      final configured =
          AiConfigStore.instance.current.live.voice.toLowerCase();
      _voice = [
        chosen,
        profileVoice,
        configured,
      ].whereType<String>().firstWhere(
            (v) => offered.contains(v),
            orElse: () => configured.isNotEmpty ? configured : 'marin',
          );
      // A failed fetch keeps the rules on screen rather than showing none.
      if (r != null) _rules = (r['instructions'] as List?) ?? [];
    });
  }

  String _voiceName(String id) {
    if (id.isEmpty) return 'Default';
    return '${id[0].toUpperCase()}${id.substring(1)}';
  }

  Future<void> _pickVoice(String v) async {
    HapticFeedback.selectionClick();
    final prev = _voice;
    setState(() => _voice = v);
    // Saved on the phone and the server; the next conversation is in it.
    final why = await VoiceChoice.save(v);
    if (!mounted) return;
    if (why != null) {
      setState(() => _voice = prev);
      // The server explains a mismatch in a sentence the user can act on
      // — show THAT, not a generic failure.
      AppFeedback.show(why, context: context, tone: FeedbackTone.error);
      return;
    }
  }

  bool _savingRule = false;

  // A failed save used to clear the box anyway, so the typed rule was
  // lost with no word why; a second tap mid-save added it twice.
  Future<void> _addRule() async {
    final t = _newRule.text.trim();
    if (t.isEmpty || _savingRule) return;
    setState(() => _savingRule = true);
    final r = await ApiService.sendJson('/profile/instructions',
        method: 'POST', body: {'instruction': t});
    if (!mounted) return;
    setState(() => _savingRule = false);
    if (r == null) {
      AppFeedback.show('Unable to save the rule. Please try again.',
          context: context, tone: FeedbackTone.error);
      return;
    }
    _newRule.clear();
    await _load();
  }

  Future<void> _removeRule(int id) async {
    final r = await ApiService.sendJson('/profile/instructions/$id',
        method: 'DELETE');
    if (!mounted) return;
    if (r == null) {
      AppFeedback.show('Unable to remove the rule. Please try again.',
          context: context, tone: FeedbackTone.error);
      return;
    }
    await _load();
  }

  Future<void> _rename(BuildContext context) async {
    HapticFeedback.selectionClick();
    final saved = await showAppSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _RenameSheet(),
    );
    if (saved != null) AppFeedback.toast('Your assistant is now called $saved.');
  }

  @override
  Widget build(BuildContext context) {
    // As the You TAB it wears the same large title as Hub and Chat — a
    // small centred "Assistant" bar under a tab labelled "You" read as a
    // different screen from the one tapped. Pushed on its own (from
    // Diagnostics) it keeps a normal app bar with a back arrow.
    final pushed = ModalRoute.of(context)?.canPop ?? false;
    // UNDER THE SAME SKY (2026-09-30): as the You tab it is clear, so the
    // shell's sky shows through as it does on Hub (a flat Neon.bg hid it
    // on this one tab); pushed, it brings its own (NeonScaffold).
    final body = SafeArea(
      top: !pushed,
      bottom: false,
      child: _loading
          ? const NeonLoader.page(semanticLabel: 'Loading your settings')
          : ListView(
              // Clears the dock and the mic on every phone.
              padding: EdgeInsets.fromLTRB(
                  16, pushed ? 8 : 18, 16, Dock.clearance(context)),
              children: [
                if (!pushed) const LargeTitle('You'),
                // Identity lives in the conversation, and the page says so.
                // Live: renaming by voice updates this card too.
                // The one lit card on the page (2026-09-30): who the
                // assistant is, in the brand's own light; every group
                // below is a calm rim.
                ValueListenableBuilder<String>(
                  valueListenable: AssistantIdentity.notifier,
                  builder: (_, n, __) => GlowCard(
                    halo: 0.5,
                    // RENAME BY HAND OR BY VOICE (owner, 2026-11-22): tap to
                    // type a new name; saying "your name is … from now on"
                    // still renames it, and this card follows either way.
                    child: AppleRow(
                      leading: IconTile(
                          Icons.auto_awesome_rounded, AppleColors.purple),
                      title: n,
                      subtitle: 'Tap to rename, or say "your name is Asha '
                          'from now on".',
                      trailing: Icon(Icons.edit_rounded,
                          color: Neon.textDim, size: 20),
                      onTap: () => _rename(context),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // HD VOICE (owner, 2026-12-16): OpenAI's voice instead of
                // the phone's, as before; it uses more credits.
                // A PAID-PLAN FEATURE (server, 2026-12-17): on the saver
                // tier the switch is off and disabled, and a tap opens the
                // plans; turned on and then refused (a 402), it says so.
                ListenableBuilder(
                  listenable: Listenable.merge([HdVoice.notifier, HdVoice.refusedAt]),
                  builder: (_, __) {
                    final allowed = AiConfigStore.instance.current.hdVoiceAllowed;
                    final hd = allowed && HdVoice.on;
                    final refused = hd && HdVoice.refusedRecently;
                    return GroupedCard(
                      dividerInset: 60,
                      children: [
                        AppleRow(
                          leading: IconTile(
                              Icons.graphic_eq_rounded, AppleColors.indigo),
                          title: 'HD Voice',
                          subtitle: !allowed
                              ? 'Available on paid plans. Your assistant '
                                  'uses the phone voice.'
                              : refused
                                  ? 'On · available on paid plans. The phone '
                                      'voice is used for now.'
                                  : hd
                                      ? 'On · OpenAI voice. Uses more credits (tokens).'
                                      : 'Off · phone voice. Turn on for the OpenAI '
                                          'voice; it uses more credits (tokens).',
                          trailing: Switch(
                            value: hd,
                            onChanged: allowed
                                ? (v) {
                                    HapticFeedback.selectionClick();
                                    HdVoice.set(v);
                                  }
                                : null,
                          ),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (!allowed) {
                              Navigator.of(context).push(MaterialPageRoute(
                                  builder: (_) => const WalletEntry()));
                              return;
                            }
                            HdVoice.set(!hd);
                          },
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),

                // PREMIUM (2026-11-12): plans, the free trial and credits.
                GroupedCard(
                  dividerInset: 60,
                  children: [
                    AppleRow(
                      leading: IconTile(
                          Icons.workspace_premium_rounded, AppleColors.purple),
                      title: 'Wallet and Plans',
                      subtitle: 'Your credits, plans and payments',
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: Neon.textDim, size: 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const WalletEntry()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // NOTIFICATIONS (2026-12-14): the optional ones can be
                // switched off; reminders and messages always arrive.
                const GroupLabel('Notifications'),
                GroupedCard(
                  dividerInset: 60,
                  children: [
                    AppleRow(
                      leading: IconTile(Icons.notifications_active_rounded, AppleColors.orange),
                      title: 'Notifications',
                      subtitle: 'Morning brief, suggestions, cashback and more',
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: Neon.textDim, size: 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const NotificationSettingsScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // MEMORY (2026-10-19): what the assistant has learned about
                // them, to review and remove.
                const GroupLabel('Memory'),
                GroupedCard(
                  dividerInset: 60,
                  children: [
                    AppleRow(
                      leading: IconTile(
                          Icons.psychology_rounded, AppleColors.indigo),
                      title: 'Stored Memories',
                      subtitle: 'What your assistant knows about you',
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: Neon.textDim, size: 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const MemoryScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // OVER OTHER APPS (2026-10-19): notification pop-ups and the
                // floating mic.
                const OverlaySection(),

                const GroupLabel('Appearance'),
                ValueListenableBuilder<ThemeMode3>(
                  valueListenable: ThemeController.mode,
                  builder: (_, mode, __) => GroupedCard(
                    dividerInset: 60,
                    children: [
                      // LIGHT / DARK (2026-11-03): one switch, applied at
                      // once and remembered. Adaptive was removed.
                      AppleRow(
                        leading: IconTile(
                            mode == ThemeMode3.dark
                                ? Icons.dark_mode_rounded
                                : Icons.light_mode_rounded,
                            AppleColors.indigo),
                        title: 'Dark Mode',
                        subtitle: mode == ThemeMode3.dark
                            ? 'On · dark appearance'
                            : 'Off · light appearance',
                        trailing: Switch(
                          value: mode == ThemeMode3.dark,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            ThemeController.setMode(
                                v ? ThemeMode3.dark : ThemeMode3.light);
                          },
                        ),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ThemeController.toggle();
                        },
                      ),
                      // In the Appearance card (2026-09-24): it floated
                      // 10 dp under it as a card with no label of its own.
                      AppleRow(
                        leading:
                            IconTile(Icons.palette_rounded, AppleColors.purple),
                        title: 'Theme Colour',
                        subtitle: 'Applied to the orb, microphone, and highlights',
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ValueListenableBuilder<Color>(
                              valueListenable: AccentController.seed,
                              builder: (_, seed, __) => Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: Neon.tile(seed),
                                  border: Border.all(color: Neon.line),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.chevron_right_rounded,
                                color: Neon.textDim, size: 20),
                          ],
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const ThemeColourScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Home's headlines (2026-09-30): a card of two when there is
                // room under what is personal; the card's ✕ turns it off.
                const GroupLabel('Home'),
                ValueListenableBuilder<bool>(
                  valueListenable: HomeMemory.instance.newsOn,
                  builder: (_, on, __) => GroupedCard(
                    dividerInset: 60,
                    children: [
                      AppleRow(
                        leading:
                            IconTile(Icons.newspaper_rounded, AppleColors.blue),
                        title: 'News on Home',
                        subtitle:
                            'Two headlines from your preferred topic, space permitting',
                        trailing: Switch(
                          value: on,
                          onChanged: (v) {
                            HapticFeedback.selectionClick();
                            HomeMemory.instance.setNewsOn(v);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // ONE VOICE CARD (2026-09-24). "ASSISTANT VOICE" sat over a
                // row called "Assistant voice", and "RECOGNISE MY VOICE"
                // over "Voice ID": a label per row, each repeating it.
                const GroupLabel('Voice'),
                GroupedCard(
                  dividerInset: 60,
                  children: [
                    AppleRow(
                      leading:
                          IconTile(Icons.graphic_eq_rounded, AppleColors.teal),
                      title: 'Assistant Voice',
                      subtitle: 'Preview and choose a voice',
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _voiceName(_voice),
                            style: TextStyle(
                                color: Neon.textLo,
                                fontSize: 14,
                                fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 6),
                          Icon(Icons.chevron_right_rounded,
                              color: Neon.textDim, size: 20),
                        ],
                      ),
                      onTap: () async {
                        final picked = await Navigator.of(context).push<String>(
                          MaterialPageRoute(
                            builder: (_) => VoicePickerScreen(
                              selectedId: _voice,
                            ),
                          ),
                        );
                        if (picked != null && mounted) await _pickVoice(picked);
                      },
                    ),
                    // "Live captions" was here: a switch nothing read
                    // (captions always show in the voice overlay),
                    // describing a conversation screen that no longer
                    // exists.
                    // "Voice ID" and "Respond only to my voice" were here
                    // (2026-09-29). Since the phone's own speech recogniser
                    // hears the owner, no audio reaches a voiceprint check,
                    // so the promise "answers only you" was no longer true.
                    // The voiceprint service and its 28 MB model were
                    // removed on 2026-10-01 (nothing streamed audio to it).
                  ],
                ),
                const SizedBox(height: 24),

                const GroupLabel('Your Avatar Identity'),
                GroupedCard(
                  dividerInset: 60,
                  children: [
                    AppleRow(
                      leading: IconTile(
                          Icons.video_camera_front_rounded, AppleColors.green),
                      title: 'Send Messages as You',
                      subtitle: 'Your face and voice on messages you send, '
                          'with your consent.',
                      // A chevron like every other row that opens a page.
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: Neon.textDim, size: 20),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => const AvatarIdentityScreen()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                const GroupLabel('Standing Rules'),
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 8),
                  child: Text(
                    'Permanent instructions the assistant follows before every '
                    'decision, e.g. "Always ask before sending messages", '
                    '"Address me by my first name". You can also state these in '
                    'conversation.',
                    // textLo: textDim fell under 4.5:1 on the ambient wash.
                    style: TextStyle(
                        color: Neon.textLo, fontSize: NeonType.footnote),
                  ),
                ),
                if (_rules.isNotEmpty) ...[
                  GroupedCard(
                    children: [
                      for (final r in _rules)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                          child: Row(children: [
                            Expanded(
                                child: Text(r['instruction'] ?? '',
                                    style: TextStyle(color: Neon.textLo))),
                            IconButton(
                              tooltip: 'Remove Rule',
                              icon: Icon(Icons.close_rounded,
                                  size: 18, color: Neon.textDim),
                              onPressed: () => _removeRule(r['id'] as int),
                            ),
                          ]),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _newRule,
                      style: TextStyle(color: Neon.textHi),
                      decoration: _dec('Add a Rule', 'Always…'),
                      onSubmitted: (_) => _addRule(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                      tooltip: 'Add Rule',
                      onPressed: _savingRule ? null : _addRule,
                      icon: Icon(Icons.add_circle_rounded, color: Neon.violet)),
                ]),
                const SizedBox(height: 24),

                const AppLockSection(),
                const SizedBox(height: 24),

                const AccountSection(),
                const SizedBox(height: 24),

                // HOME-SCREEN WIDGETS (2026-11-08): the picker the app
                // offers once on opening, for whoever said "Not now".
                const GroupLabel('Home Screen'),
                GroupedCard(
                  dividerInset: 60,
                  children: [
                    AppleRow(
                      leading: IconTile(Icons.widgets_rounded, AppleColors.purple),
                      title: 'Home-Screen Widgets',
                      subtitle: 'Ask Bar, My Day, Shortcuts, and Orb',
                      onTap: () => showWidgetPicker(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                const GroupLabel('About & Legal'),
                GroupedCard(
                  children: [
                    if (AppUpdateService.enabled) const _CheckForUpdatesRow(),
                    AppleRow(
                      leading: IconTile(Icons.support_agent_rounded, AppleColors.blue),
                      title: 'Help & Feedback',
                      subtitle: 'Report a problem or suggest an idea',
                      trailing: Icon(Icons.chevron_right_rounded,
                          color: Neon.textDim, size: 20),
                      onTap: () => HelpFeedbackSheet.show(context),
                    ),
                    _legalRow('Privacy Policy', '/legal/privacy'),
                    _legalRow('Terms & Conditions', '/legal/terms'),
                  ],
                ),
              ],
            ),
    );
    if (pushed) {
      return NeonScaffold(appBar: appleAppBar(context, 'Settings'), body: body);
    }
    return Scaffold(backgroundColor: Colors.transparent, body: body);
  }

  Widget _legalRow(String label, String path) => AppleRow(
        title: label,
        trailing:
            Icon(Icons.open_in_new_rounded, size: 16, color: Neon.textDim),
        onTap: () async {
          // No browser (or a blocked one) used to make this row do nothing.
          final ok = await launchUrl(Uri.parse('${ApiService.baseUrl}$path'),
                  mode: LaunchMode.externalApplication)
              .catchError((_) => false);
          if (!ok) {
            AppFeedback.toast('Unable to open $label. Please try again.',
                tone: FeedbackTone.error);
          }
        },
      );

  InputDecoration _dec(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle: TextStyle(color: Neon.textLo),
        hintStyle: TextStyle(color: Neon.textDim),
        filled: true,
        fillColor: Neon.surface,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none),
      );
}

/// Type the assistant's new name. Saved to the profile (the same route the
/// first-run naming uses); a name the server refuses — say, a male name on
/// a female voice — comes back with its own sentence, shown under the field.
class _RenameSheet extends StatefulWidget {
  const _RenameSheet();

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _name = TextEditingController(
      text: AssistantIdentity.name == AssistantIdentity.fallback ? '' : AssistantIdentity.name);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? get _problem {
    final n = _name.text.trim();
    if (n.isEmpty) return null;
    if (n.length > 24) return 'Please keep the name to 24 characters or fewer.';
    if (!RegExp(r"^[\p{L}\p{M}][\p{L}\p{M} .'-]*$", unicode: true).hasMatch(n)) {
      return 'Please use letters only.';
    }
    return null;
  }

  Future<void> _save() async {
    final n = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.isEmpty || _problem != null || _busy) return;
    if (n == AssistantIdentity.name) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ApiService.sendJson('/profile/assistant', method: 'PUT', body: {'name': n});
    if (!mounted) return;
    if (r == null || r['rejected'] == true) {
      setState(() {
        _busy = false;
        _error = (r?['message'] as String?) ??
            'Unable to save the name. Check your connection and try again.';
      });
      return;
    }
    await AssistantIdentity.set(n);
    unawaited(AssistantEngine.instance.nameChanged());
    HapticFeedback.lightImpact();
    if (mounted) Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final problem = _problem;
    final n = _name.text.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Rename Your Assistant',
                style: NeonType.manrope(19, FontWeight.w800).copyWith(color: Neon.textHi)),
            const SizedBox(height: 6),
            Text('This is the name your assistant answers to and uses everywhere in the app.',
                style: NeonType.manrope(14, FontWeight.w500).copyWith(color: Neon.textLo, height: 1.4)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 24,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _save(),
              style: NeonType.manrope(17, FontWeight.w700).copyWith(color: Neon.textHi),
              decoration: InputDecoration(
                hintText: 'For example, Asha',
                counterText: '',
                filled: true,
                fillColor: Neon.surfaceHigh,
                errorText: problem ?? _error,
                errorMaxLines: 3,
                prefixIcon: Icon(Icons.auto_awesome_rounded, color: Neon.violet, size: 20),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            ApplePrimaryButton(
              label: _busy ? 'Saving…' : 'Save Name',
              icon: Icons.check_rounded,
              onPressed: n.isEmpty || problem != null || _busy ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}

/// CHECK FOR UPDATES (owner, 2026-11-23): the in-app updater on demand.
/// A newer build opens the update sheet (download with progress, then
/// install); otherwise one line says this build is the latest. Updates
/// also arrive on their own, quietly (AppUpdateService).
class _CheckForUpdatesRow extends StatefulWidget {
  const _CheckForUpdatesRow();

  @override
  State<_CheckForUpdatesRow> createState() => _CheckForUpdatesRowState();
}

class _CheckForUpdatesRowState extends State<_CheckForUpdatesRow> {
  int _build = 0;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    AppUpdateService.runningBuild().then((b) {
      if (mounted) setState(() => _build = b);
    });
  }

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final latest = await AppUpdateService.instance.publishedBuild();
      if (!mounted) return;
      final verdict = AppUpdateService.checkVerdict(latest, _build);
      if (verdict != null) {
        AppFeedback.toast(verdict,
            tone: latest == null ? FeedbackTone.error : FeedbackTone.success);
        return;
      }
      await AppUpdateService.instance
          .check(context, force: true, userAsked: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppleRow(
        leading: IconTile(Icons.system_update_rounded, AppleColors.green),
        title: 'Check for Updates',
        subtitle: _busy
            ? 'Checking…'
            : _build > 0
                ? 'Build $_build'
                : 'Get the newest version',
        trailing:
            Icon(Icons.chevron_right_rounded, color: Neon.textDim, size: 20),
        onTap: _check,
      );
}
