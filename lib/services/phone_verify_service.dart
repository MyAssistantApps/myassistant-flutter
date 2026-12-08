import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_service.dart';
import 'auth_service.dart';
import '../core/log.dart';

/// PROVING THE USER'S OWN NUMBER — Firebase Phone Number Verification.
///
/// The number is what other people's agents address messages to, so it
/// has to be PROVEN rather than typed. Owner, 2026-09-29: the SMS code is
/// gone "completely". Google now reads the number of the SIM in this phone
/// from its carrier, after Android's own consent sheet, and signs it into a
/// token for our Firebase project ("hari/phone_number",
/// PhoneNumberVerificationBridge.kt). That token, not any digits, goes to
/// POST /phone/verify, which checks it against Google's keys before
/// writing anything. A caller therefore cannot register a number they do
/// not control.
///
/// Google does this only where the carrier takes part: 12 countries in
/// September 2026, India not among them. There the number is proven by a
/// VOICE CALL (2026-11-14): our caller rings it and reads a 6-digit code,
/// which the user types back (POST /phone/call-code, /phone/call-verify).
/// The server's TESTING switch (a typed number) remains only while the
/// server still offers it.
class PhoneVerifyService {
  PhoneVerifyService({
    SimNumberPort? sim,
    Future<Map<String, dynamic>?> Function(String path)? getJson,
    Future<http.Response> Function(String path, Map<String, dynamic> body)? post,
    Future<void> Function()? refreshUser,
  })  : _sim = sim ?? const SimNumberChannel(),
        _getJson = getJson ?? ApiService.getJson,
        _post = post ?? _httpPost,
        _refreshUser = refreshUser ?? AuthService.instance.refreshUser;

  static final PhoneVerifyService instance = PhoneVerifyService();

  final SimNumberPort _sim;
  final Future<Map<String, dynamic>?> Function(String path) _getJson;
  final Future<http.Response> Function(String path, Map<String, dynamic> body) _post;
  final Future<void> Function() _refreshUser;

  static Future<http.Response> _httpPost(String path, Map<String, dynamic> body) =>
      http.post(
        Uri.parse('${ApiService.baseUrl}$path'),
        headers: {'Content-Type': 'application/json', ...ApiService.authHeaders},
        body: jsonEncode(body),
        // A connection that opens and then says nothing left "Verifying Your
        // Number" up for ever, with Sign Out disabled while it waited
        // (2026-11-25). The callers already treat a throw as "unable to
        // reach the server".
      ).timeout(postTimeout);

  /// How long a verification request may take before it counts as failed.
  static const Duration postTimeout = Duration(seconds: 30);

  /// Which ways in this phone AND this server allow. Asked rather than
  /// assumed, so no button appears that the other side would refuse.
  Future<PhoneVerifyMethods> methods() async {
    Map<String, dynamic>? server;
    try {
      server = await _getJson('/phone/methods');
    } catch (_) {
      server = null;
    }
    if (server == null) return const PhoneVerifyMethods(sim: false, typed: false, reached: false);
    final sim = server['sim'] == true && await _sim.supported();
    return PhoneVerifyMethods(
        sim: sim,
        call: server['call'] == true,
        channel: server['channel'] is String && '${server['channel']}'.isNotEmpty
            ? '${server['channel']}'
            : 'call',
        channels: [
          for (final c in (server['channels'] is List ? server['channels'] as List : const []))
            if (c is String) c
        ],
        typed: server['typed'] == true,
        skip: server['skip'] == true);
  }

  /// Android's consent sheet, then the server. Null on success, or words
  /// safe to show the user.
  Future<String?> verifyWithSim() async {
    final got = await _sim.verify();
    if (!got.ok) {
      AppLog.add('phone', 'SIM check failed: ${got.code} ${got.message}');
      return wordsFor(got.code);
    }
    return _register('/phone/verify', {'pnvToken': got.token});
  }

  /// TESTING ONLY — claim a typed number. The server enforces the same
  /// normalisation and one-number-one-account rule as the real path, and
  /// refuses it unless its switch is on.
  Future<String?> devVerify(String e164) => _register('/phone/dev-verify', {'phone': e164});

  /// TESTING — finish registration without a number. The server remembers
  /// it on the account, so signing in again does not ask again. False when
  /// the server did not take it (an older server, or no connection).
  Future<bool> skip() async {
    try {
      final r = await _post('/phone/skip', const {});
      if (r.statusCode >= 300) return false;
      await _refreshUser();
      AppLog.add('phone', 'number step skipped');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// How the last code was actually sent: 'whatsapp', 'sms' or 'call'.
  /// The server may fall back from WhatsApp to SMS by itself.
  String? lastChannel;

  /// Sends a code to [e164] (WhatsApp, SMS, or our caller reads it out;
  /// [via] asks for one). Null when it is on its way, or words safe to show.
  Future<String?> requestCall(String e164, {String? via}) async {
    try {
      final r = await _post('/phone/call-code', {'phone': e164, if (via != null) 'via': via});
      if (r.statusCode == 409) return 'This number is already registered to another account.';
      if (r.statusCode >= 300) return _errorOf(r) ?? 'Unable to send the code. Please try again.';
      String? channel;
      try {
        final d = jsonDecode(r.body);
        if (d is Map && d['channel'] is String) channel = d['channel'] as String;
      } catch (_) {}
      lastChannel = channel ?? via ?? 'call';
      AppLog.add('phone', 'verification code requested ($lastChannel)');
      return null;
    } catch (_) {
      return 'Unable to reach the server. Check your connection.';
    }
  }

  /// The code the caller read out. Null on success (the number is now theirs).
  Future<String?> verifyCallCode(String e164, String code) =>
      _register('/phone/call-verify', {'phone': e164, 'code': code});

  static String? _errorOf(http.Response r) {
    try {
      final d = jsonDecode(r.body);
      return d is Map ? d['error'] as String? : null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _register(String path, Map<String, dynamic> body) async {
    try {
      final r = await _post(path, body);
      if (r.statusCode == 409) {
        // One number, one account — deliberately not silently reassigned.
        return 'This number is already registered to another account.';
      }
      if (r.statusCode >= 300) {
        Object? decoded;
        try {
          decoded = jsonDecode(r.body);
        } catch (_) {}
        return (decoded is Map ? decoded['error'] as String? : null) ??
            'Unable to register this number.';
      }
      // Refresh so the gate sees phoneVerified and lets the user through.
      await _refreshUser();
      AppLog.add('phone', 'verified via $path');
      return null;
    } catch (_) {
      return 'Unable to reach the server. Check your connection.';
    }
  }

  /// What the user reads when the phone's side did not finish.
  static String wordsFor(String code) => switch (code) {
        'cancelled' => 'The confirmation was closed. Tap Confirm to try again.',
        'unsupported' => "Your network does not yet support automatic number confirmation.",
        'not_enabled' => 'Number confirmation is not yet enabled for this app.',
        'network' => 'Unable to connect. Check your internet connection.',
        _ => 'Unable to confirm your number. Please try again.',
      };
}

/// TESTING: INTO THE APP WITHOUT A NUMBER (owner, 2026-11-30: "add a button
/// to bypass that" while number verification is not set up).
///
/// The verify screen offers it ONLY while the server's testing switch (a
/// typed number) is on, and it lapses by itself once that switch is turned
/// off for the market release: [restore] asks the server again at every
/// launch. The account then has no number, so other people's assistants
/// cannot reach it, and the server still refuses what needs a verified one.
class PhoneGateSkip {
  PhoneGateSkip._();
  static const prefKey = 'phone_gate_skipped_v1';

  /// True while this account has chosen to go in without a number.
  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  static Future<void> skip() async {
    active.value = true;
    try {
      (await SharedPreferences.getInstance()).setBool(prefKey, true);
    } catch (_) {}
  }

  static Future<void> clear() async {
    active.value = false;
    try {
      (await SharedPreferences.getInstance()).remove(prefKey);
    } catch (_) {}
  }

  /// At launch, once signed in: honour an earlier skip, unless the server
  /// has since stopped allowing it. No answer (offline) changes nothing.
  static Future<void> restore({PhoneVerifyService? service}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(prefKey) != true) return;
    } catch (_) {
      return;
    }
    active.value = true;
    final m = await (service ?? PhoneVerifyService.instance).methods();
    if (m.reached && !m.canSkip) await clear();
  }
}

/// What the verify screen may offer.
class PhoneVerifyMethods {
  const PhoneVerifyMethods(
      {required this.sim,
      required this.typed,
      this.call = false,
      this.channel = 'call',
      this.channels = const [],
      this.skip = false,
      this.reached = true});

  /// The number can be added later (owner, 2026-12-08: the phone step is
  /// optional at sign-up). Older servers do not say, which means no.
  final bool skip;

  /// "Not Now" (or, while testing, "Skip Verification") may be offered.
  bool get canSkip => skip || typed;

  /// Every way the server can send a code, best first.
  final List<String> channels;

  bool get canSms => channels.contains('sms');

  /// A 6-digit code can be sent to the number (Indian numbers).
  final bool call;

  /// How the code travels: 'whatsapp' (2026-12-03) or 'call' (our caller
  /// reads it out). Older servers do not say, which means 'call'.
  final String channel;

  bool get byWhatsApp => channel == 'whatsapp';

  /// Google can confirm this SIM's number, and the server takes its token.
  final bool sim;

  /// The server's testing switch: a typed number is accepted.
  final bool typed;

  /// False when the server did not answer at all.
  final bool reached;
}

class SimNumberResult {
  const SimNumberResult.ok(this.token)
      : ok = true,
        code = '',
        message = '';
  const SimNumberResult.failed(this.code, [this.message = ''])
      : ok = false,
        token = '';

  final bool ok;
  final String token;
  final String code;
  final String message;
}

/// The phone's side, replaceable in tests.
abstract class SimNumberPort {
  Future<bool> supported();
  Future<SimNumberResult> verify();
}

class SimNumberChannel implements SimNumberPort {
  const SimNumberChannel();

  static const _ch = MethodChannel('hari/phone_number');

  @override
  Future<bool> supported() async {
    try {
      final r = await _ch.invokeMapMethod<String, dynamic>('support');
      return r?['supported'] == true;
    } catch (_) {
      // No channel (iOS, tests) or no answer: not available here.
      return false;
    }
  }

  @override
  Future<SimNumberResult> verify() async {
    try {
      final r = await _ch.invokeMapMethod<String, dynamic>('verify');
      if (r == null) return const SimNumberResult.failed('failed');
      if (r['ok'] == true && (r['token'] as String? ?? '').isNotEmpty) {
        return SimNumberResult.ok(r['token'] as String);
      }
      return SimNumberResult.failed(r['code'] as String? ?? 'failed', r['message'] as String? ?? '');
    } catch (e) {
      return SimNumberResult.failed('failed', '$e');
    }
  }
}
