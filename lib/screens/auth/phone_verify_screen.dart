import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../widgets/glow_cta.dart';
import '../../services/auth_service.dart';
import '../../services/phone_verify_service.dart';

/// Mandatory step between signing in and reaching the assistant.
///
/// It is blocking on purpose. The whole point of a verified number is that
/// other people's agents can deliver to it; an account without one is
/// unreachable, so letting it through would create users who silently never
/// receive anything.
///
/// No SMS code (owner, 2026-09-29): Google confirms the number of the SIM
/// in this phone with its carrier (PhoneVerifyService). Where the carrier
/// does not take part (India), our caller rings the number and reads a
/// 6-digit code to type back (2026-11-14). The server's testing switch (a
/// typed number) shows only while the server still offers it.
///
/// Styled as part of ONE onboarding flow with the auth and naming screens:
/// plain ground, left-aligned headline, theme fields, ink primary button.
class PhoneVerifyScreen extends StatefulWidget {
  const PhoneVerifyScreen({super.key, this.service, this.asPage = false});

  /// Tests pass their own; the app uses [PhoneVerifyService.instance].
  final PhoneVerifyService? service;

  /// OPENED FROM INSIDE THE APP (2026-12-17: "Verify your number to start
  /// your free trial" in the Wallet), not as the sign-up gate: it has a
  /// back arrow, no Skip or Sign Out, and closes itself (true) once the
  /// number is verified.
  final bool asPage;

  @override
  State<PhoneVerifyScreen> createState() => _PhoneVerifyScreenState();
}

class _PhoneVerifyScreenState extends State<PhoneVerifyScreen> {
  late final PhoneVerifyService _svc =
      widget.service ?? PhoneVerifyService.instance;
  final _phone = TextEditingController();
  final _code = TextEditingController();

  /// The number a code was called to; non-null = waiting for the code.
  String? _calledTo;

  /// How the code that is on its way was sent ('whatsapp', 'sms', 'call').
  String? _sentBy;

  /// Seconds before "Call me again" is offered.
  int _cooldown = 0;
  Timer? _tick;

  /// Default matches the backend's DEFAULT_PHONE_REGION.
  final _dial = TextEditingController(text: '+91');

  /// Null while the phone and the server are asked what they allow.
  PhoneVerifyMethods? _methods;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.asPage) AuthService.instance.addListener(_onAuth);
    _check();
  }

  bool _closed = false;

  /// Page mode: verified (the account now says so) — back to where it was.
  void _onAuth() {
    if (_closed || !mounted || AuthService.instance.user?.phoneVerified != true) return;
    _closed = true;
    Navigator.of(context).maybePop(true);
  }

  Future<void> _check() async {
    if (_methods != null || _error != null) {
      setState(() {
        _methods = null;
        _error = null;
      });
    }
    final m = await _svc.methods();
    if (mounted) setState(() => _methods = m);
  }

  @override
  void dispose() {
    if (widget.asPage) AuthService.instance.removeListener(_onAuth);
    _tick?.cancel();
    _code.dispose();
    _phone.dispose();
    _dial.dispose();
    super.dispose();
  }

  String get _dialCode {
    final t = _dial.text.trim();
    return t.startsWith('+') ? t : '+$t';
  }

  String get _e164 => '$_dialCode${_phone.text.replaceAll(RegExp(r'\D'), '')}';

  Future<void> _viaSim() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await _svc.verifyWithSim();
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  Future<void> _typed() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6) {
      setState(() => _error = 'Enter your phone number.');
      return;
    }
    await _claimTyped();
  }

  /// TESTING: "Skip Verification". With a number entered it is claimed
  /// without proof, as before; with none, the app opens without a number.
  Future<void> _skip() async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 6) return _claimTyped();
    setState(() {
      _busy = true;
      _error = null;
    });
    // On the account, so signing in again does not ask again; on this
    // phone too, so it opens at once and with a server that lacks it.
    await _svc.skip();
    await PhoneGateSkip.skip();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _claimTyped() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await _svc.devVerify(_e164);
    if (mounted) {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  Future<void> _callMe({String? via}) async {
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (_calledTo == null && digits.length < 10) {
      setState(() => _error = 'Enter your 10-digit mobile number.');
      return;
    }
    final to = _calledTo ?? _e164;
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await _svc.requestCall(to, via: via);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      if (err == null) {
        _calledTo = to;
        _sentBy = _svc.lastChannel;
        _code.clear();
        _startCooldown();
      }
    });
  }

  void _startCooldown() {
    _tick?.cancel();
    _cooldown = 45;
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _cooldown--);
      if (_cooldown <= 0) t.cancel();
    });
  }

  Future<void> _submitCode() async {
    final to = _calledTo;
    final code = _code.text.replaceAll(RegExp(r'\D'), '');
    if (to == null) return;
    if (code.length != 6) {
      setState(() => _error = _sentBy == 'whatsapp'
          ? 'Enter the 6-digit code from WhatsApp.'
          : _sentBy == 'sms'
              ? 'Enter the 6-digit code from the SMS.'
              : 'Enter the 6-digit code from the call.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await _svc.verifyCallCode(to, code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
    });
    if (err == null) HapticFeedback.mediumImpact();
  }

  String get _lead {
    final m = _methods;
    if (m == null) return 'Checking your SIM…';
    if (m.sim) {
      return 'Your number allows friends and family to reach you through their '
          'assistant. Google confirms the number of the SIM in this phone '
          'with your network; no code is required.';
    }
    if (!m.reached) return 'Unable to connect. Check your internet connection.';
    if (m.call) {
      final to = _calledTo;
      if (to != null && _sentBy == 'sms') {
        return 'A 6-digit code was sent to $to by SMS. Enter it below.';
      }
      if (to != null && _sentBy == 'whatsapp') {
        return 'A 6-digit code was sent to $to on WhatsApp. Enter it below.';
      }
      if (to == null && (m.byWhatsApp || m.channel == 'sms')) {
        return 'Your number allows friends and family to reach you through their assistant. '
            '${m.byWhatsApp ? 'We will send a 6-digit code to this number on WhatsApp.' : 'We will send a 6-digit code to this number by SMS.'}';
      }
      return to == null
          ? 'Your number allows friends and family to reach you through their assistant. '
              "We will call your number and read out a 6-digit code."
          : "Calling $to now. Answer, note the 6-digit code, and "
              'enter it below.';
    }
    if (m.typed) {
      return 'Your number allows friends and family to reach you through their '
          'assistant. Enter your number to continue.';
    }
    return "Your network is not yet able to confirm numbers automatically, so this "
        'step is currently unavailable on this phone.';
  }

  @override
  Widget build(BuildContext context) {
    // Under Home's sky, the lit mark and one lit action (2026-09-30).
    return NeonScaffold(
      appBar: widget.asPage
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              foregroundColor: Neon.textHi)
          : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandMark(icon: Icons.verified_user_rounded),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Verify Your Number',
                    style: GoogleFonts.interTight(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: Neon.textHi,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _lead,
                    style: TextStyle(
                        color: Neon.textLo, fontSize: 15, height: 1.45),
                  ),
                  const SizedBox(height: 26),
                  // The number field: for the call, the typed path, and the
                  // skip (testing) whenever the server allows a typed number.
                  if (_calledTo == null &&
                      (_methods?.typed == true ||
                          (_methods?.sim == false && _methods?.call == true)))
                    Row(
                      children: [
                        SizedBox(
                          width: 96,
                          child: TextField(
                            controller: _dial,
                            keyboardType: TextInputType.phone,
                            decoration:
                                const InputDecoration(labelText: 'Code'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _phone,
                            keyboardType: TextInputType.phone,
                            autofocus: _methods?.sim != true,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (_methods?.sim == false && _calledTo != null)
                    TextField(
                      controller: _code,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      onChanged: (v) {
                        if (v.length == 6 && !_busy) _submitCode();
                      },
                      style: GoogleFonts.interTight(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 10,
                          color: Neon.textHi),
                      decoration: const InputDecoration(
                        labelText: '6-Digit Code',
                        counterText: '',
                      ),
                    ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Neon.error.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline_rounded,
                              color: Neon.error, size: 19),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(_error!,
                                style: TextStyle(
                                    color: Neon.errorInk,
                                    fontSize: 14,
                                    height: 1.3)),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (_busy || _methods == null)
                    const GlowCta(
                      label: '',
                      busy: true,
                      busyLabel: 'Verifying Your Number',
                      onPressed: null,
                    )
                  else if (_methods!.sim)
                    GlowCta(
                      label: 'Confirm with SIM',
                      onPressed: _viaSim,
                    )
                  else if (_methods!.call && _calledTo != null)
                    GlowCta(label: 'Verify', onPressed: _submitCode)
                  else if (_methods!.call)
                    GlowCta(
                        label: _methods!.byWhatsApp
                            ? 'Send Code on WhatsApp'
                            : _methods!.channel == 'sms'
                                ? 'Send Code by SMS'
                                : 'Request Code by Call',
                        onPressed: _callMe)
                  else if (_methods!.typed)
                    GlowCta(
                      label: 'Continue',
                      onPressed: _typed,
                    )
                  else
                    // The only way forward from here, so it is the primary
                    // button, not a link: offline it retries the server;
                    // on a network that cannot confirm it checks again (a
                    // new SIM, or the testing switch turned on).
                    GlowCta(
                      label: _methods!.reached ? 'Check Again' : 'Retry',
                      onPressed: _check,
                    ),
                  if (_methods?.call == true &&
                      _methods?.sim == false &&
                      _calledTo != null)
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _calledTo = null;
                                    _error = null;
                                  }),
                          child: const Text('Change Number'),
                        ),
                        // Not on WhatsApp, or the message did not arrive.
                        if (_sentBy == 'whatsapp' && _methods!.canSms)
                          TextButton(
                            // After 15 seconds: WhatsApp often accepts a message for a
                            // number not on it and only fails it later.
                            onPressed: _busy || _cooldown > 30 ? null : () => _callMe(via: 'sms'),
                            child: const Text('Send by SMS Instead'),
                          ),
                        TextButton(
                          onPressed: _busy || _cooldown > 0
                              ? null
                              : () => _callMe(via: _sentBy == 'sms' ? 'sms' : null),
                          child: Text(_sentBy != 'call'
                              ? (_cooldown > 0
                                  ? 'Send Again in ${_cooldown}s'
                                  : 'Send Again')
                              : (_cooldown > 0
                                  ? 'Call Again in ${_cooldown}s'
                                  : 'Call Again')),
                        ),
                      ],
                    ),
                  // TESTING PHASE (owner, 2026-11-21: every user is a tester,
                  // and SIM checks fail on Wi-Fi): while the server allows a
                  // typed number, anyone can skip the SIM check or the call.
                  // With no number entered it opens the app without one
                  // (owner, 2026-11-30); it goes when the switch goes.
                  if (!widget.asPage && !_busy && _methods?.typed == true && _calledTo == null) ...[
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _skip,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: Neon.textHi,
                        side: BorderSide(color: Neon.textLo.withValues(alpha: 0.5)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Skip Verification',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'For testing. Without a number, other people\'s assistants cannot reach you.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Neon.textLo, fontSize: NeonType.footnote, height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 6),
                  if (!widget.asPage)
                    TextButton(
                      onPressed:
                          _busy ? null : () => AuthService.instance.signOut(),
                      child: Text('Sign Out',
                          style: TextStyle(
                              color: Neon.textLo, fontSize: NeonType.footnote)),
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
