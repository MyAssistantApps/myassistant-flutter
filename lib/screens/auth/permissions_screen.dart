import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../widgets/glow_cta.dart';
import '../../services/call_history.dart';
import '../../services/contacts_sync_service.dart';
import '../../services/funnel.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  THE MICROPHONE — the one permission asked during registration.
///
///  Owner, 2026-12-02: a quicker first minute. This screen used to list six
///  permissions; it now asks for the microphone (the app is a voice
///  assistant) and, straight after, notifications (reminders are silent
///  without them). Contacts and Phone are asked from the Get Started card
///  on Home, when the user wants calls ([requestCallingPermissions]);
///  camera and location are asked by the feature that needs them.
///
///  The microphone is still never a wall: a user who declines continues by
///  typing. The app reports what is granted on every turn, so the assistant
///  explains a blocked feature instead of promising it.
/// ─────────────────────────────────────────────────────────────────────────

class _PermItem {
  const _PermItem(this.p, this.icon, this.color, this.title, this.why,
      {this.check, this.ask});
  final Permission p;
  final IconData icon;
  final Color color;
  final String title;
  final String why;

  /// Replace permission_handler for this row (see [_phoneStatus]).
  final Future<PermissionStatus> Function()? check;
  final Future<PermissionStatus> Function()? ask;

  Future<PermissionStatus> status() => check != null ? check!() : p.status;
  Future<PermissionStatus> request() => ask != null ? ask!() : p.request();
}

// THE "PHONE" ROW IS THE PHONE, NOT CALL HISTORY.
//
// READ_CALL_LOG joined the manifest on 2026-09-24 ("any missed calls?"),
// and permission_handler folds it into Permission.phone: requesting that
// group here showed the call-history dialog to every new owner at
// onboarding, and its status reads "denied" until call history is shared
// too. Call history is asked only the first time the owner asks about his
// calls (with its own one-line explainer), so this row asks for the phone
// permissions alone, natively (CallLogBridge "requestPhone"), and reads
// them one by one. Off Android (no native side) it is the plain group.

Future<PermissionStatus> _phoneStatus() async {
  final exact = await CallHistory.permissions();
  if (exact == null) return Permission.phone.status;
  return exact['phoneState'] == true && exact['callPhone'] == true
      ? PermissionStatus.granted
      : PermissionStatus.denied;
}

Future<PermissionStatus> _phoneRequest() async {
  switch (await CallHistory.requestPhone()) {
    case 'granted':
      return PermissionStatus.granted;
    case 'blocked':
      return PermissionStatus.permanentlyDenied;
    case 'unavailable':
      // Never the group on Android: that is the call-history dialog.
      if (defaultTargetPlatform != TargetPlatform.android) {
        return Permission.phone.request();
      }
      return _phoneStatus();
    default:
      return _phoneStatus();
  }
}

final List<_PermItem> _kRequired = [
  _PermItem(Permission.microphone, Icons.mic_rounded, AppleColors.orange,
      'Microphone', 'Required to talk to your assistant.'),
];

/// What "Call Alan" needs: the names, and the right to place the call.
final List<_PermItem> _kCalling = [
  _PermItem(Permission.contacts, Icons.contacts_rounded, AppleColors.blue,
      'Contacts', 'So "Call Alan" reaches the right person.'),
  _PermItem(Permission.phone, Icons.call_rounded, AppleColors.green, 'Phone',
      'Required to place the calls you request.',
      check: _phoneStatus, ask: _phoneRequest),
];

/// True when the assistant can already look up a name and place the call.
/// Never prompts.
Future<bool> callingPermissionsGranted() async {
  try {
    for (final item in _kCalling) {
      if (!(await item.status()).isGranted) return false;
    }
    return true;
  } catch (_) {
    return false;
  }
}

/// Asks for Contacts and Phone, in that order (the Get Started card on
/// Home). Returns 'granted', 'denied', or 'blocked' when Android will not
/// ask again and only Settings can allow it.
Future<String> requestCallingPermissions() async {
  var blocked = false;
  var all = true;
  for (final item in _kCalling) {
    try {
      var st = await item.status();
      if (!st.isGranted) st = await item.request();
      if (!st.isGranted) all = false;
      if (st.isPermanentlyDenied) blocked = true;
    } catch (_) {
      all = false;
    }
  }
  if (all) {
    // Contacts just became readable: sync names now, so the very first
    // "call Alan" can already resolve.
    ContactsSyncService.instance.maybeSync(force: true);
  }
  return all ? 'granted' : (blocked ? 'blocked' : 'denied');
}

/// TYPING ONLY (product audit 2026-11-21): a user who declines the
/// microphone still gets the whole app — chat, reminders, the workspace —
/// instead of a gate they cannot pass. The orb asks for the microphone
/// again the first time it is tapped.
const kMicSkippedPref = 'perm_mic_skipped_v1';

/// Launch-time check used by the setup gate: true when every REQUIRED
/// permission (the microphone) is granted, or the user chose to continue
/// by typing. Never prompts.
Future<bool> allRequiredPermissionsGranted() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(kMicSkippedPref) == true) return true;
    for (final item in _kRequired) {
      if (!await item.p.status.isGranted) return false;
    }
    return true;
  } catch (_) {
    // If the platform check itself fails, show the gate — it re-verifies.
    return false;
  }
}

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen>
    with WidgetsBindingObserver {
  bool _busy = false;
  bool _blocked = false; // permanently denied → only Settings can allow it
  bool _declined = false;
  bool _finished = false;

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

  /// Coming back from the system Settings screen lands here: a microphone
  /// allowed there is picked up without another tap.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<bool> _micGranted() async {
    try {
      return await Permission.microphone.status.isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<void> _refresh() async {
    if (await _micGranted()) _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    Funnel.step('permissions_done');
    widget.onDone();
  }

  Future<void> _continueTyping() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(kMicSkippedPref, true);
    } catch (_) {}
    _finish();
  }

  Future<void> _allow() async {
    if (_busy) return;
    setState(() => _busy = true);
    var st = PermissionStatus.denied;
    try {
      st = await Permission.microphone.request();
    } catch (_) {}
    if (st.isGranted) {
      // Reminders are silent without this; Android shows its own dialog.
      // Declining it never holds the user here.
      try {
        await Permission.notification.request();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _declined = !st.isGranted;
      _blocked = st.isPermanentlyDenied;
    });
    if (st.isGranted) _finish();
  }

  @override
  Widget build(BuildContext context) {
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
                    child: BrandMark(icon: Icons.mic_rounded),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Allow the Microphone',
                    style: GoogleFonts.interTight(
                      fontSize: NeonType.title2,
                      fontWeight: FontWeight.w700,
                      color: Neon.textHi,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'You talk, your assistant listens. It hears you only '
                    'while you are speaking to it.',
                    style: TextStyle(
                        color: Neon.textLo,
                        fontSize: NeonType.body,
                        height: 1.45),
                  ),
                  if (_declined) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Neon.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(Neon.rSm),
                      ),
                      child: Text(
                          _blocked
                              ? 'The microphone is blocked by Android. Open '
                                  'Settings, allow Microphone under '
                                  'Permissions, then return to the app.'
                              : 'The microphone was not allowed. Allow it to '
                                  'talk, or continue by typing.',
                          style: TextStyle(
                              color: Neon.errorInk,
                              fontSize: NeonType.footnote,
                              height: 1.4)),
                    ),
                  ],
                  const SizedBox(height: 24),
                  GlowCta(
                    label: _blocked ? 'Open Settings' : 'Allow Microphone',
                    busy: _busy,
                    busyLabel: 'Requesting Access',
                    onPressed: _blocked ? openAppSettings : _allow,
                  ),
                  // Without the microphone, the app still works by typing.
                  if (_declined && !_busy) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _continueTyping,
                      style: TextButton.styleFrom(
                          minimumSize: const Size.fromHeight(48)),
                      child: Text('Continue With Typing Only',
                          style: TextStyle(
                              color: Neon.textLo, fontSize: NeonType.body)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
