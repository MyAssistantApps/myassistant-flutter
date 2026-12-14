import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../services/app_feedback.dart';
import '../../services/auth_service.dart';
import '../../widgets/glow_cta.dart';
import 'auth_strings.dart';

/// FORGOT PASSWORD (2026-12-14). An email account proves it is the owner's
/// with the phone number it verified: the server sends a 6-digit code
/// there (POST /auth/forgot), and the code sets a new password and signs in
/// (POST /auth/reset). Two steps on one screen: the email, then the code
/// and the new password.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.strings, this.email = '', this.auth});
  final AuthStrings strings;
  final String email;

  /// Test seam.
  final AuthService? auth;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  AuthService get _auth => widget.auth ?? AuthService.instance;
  AuthStrings get _t => widget.strings;
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _sent = false;
  bool _busy = false;
  bool _obscure = true;
  String? _note;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final said = await _auth.requestPasswordReset(_email.text);
      if (!mounted) return;
      setState(() {
        _sent = true;
        _note = said;
      });
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _auth.resetPassword(email: _email.text, code: _code.text, password: _password.text);
      if (!mounted) return;
      AppFeedback.show(_t.resetDone, context: context);
      // Signed in: the screen underneath is already the app.
      Navigator.of(context).pop(true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeonScaffold(
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, title: Text(_t.resetTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
          child: Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(_sent ? (_note ?? '') : _t.resetIntro,
                  style: TextStyle(color: Neon.textLo, fontSize: 15, height: 1.45)),
              const SizedBox(height: 18),
              TextFormField(
                controller: _email,
                enabled: !_sent,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: _t.email, prefixIcon: const Icon(Icons.mail_outline_rounded)),
                validator: (v) {
                  final t = (v ?? '').trim();
                  return t.isEmpty || !t.contains('@') || !t.contains('.') ? _t.invalidEmail : null;
                },
              ),
              if (_sent) ...[
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('reset-code'),
                  controller: _code,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  decoration: InputDecoration(labelText: _t.code6, prefixIcon: const Icon(Icons.pin_outlined)),
                  validator: (v) => (v ?? '').trim().length == 6 ? null : _t.code6,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const ValueKey('reset-password'),
                  controller: _password,
                  obscureText: _obscure,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: InputDecoration(
                    labelText: _t.newPassword,
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _obscure ? _t.showPassword : _t.hidePassword,
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: (v) => (v ?? '').length < 8 ? _t.min8 : null,
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 14),
                Text(_error!, style: TextStyle(color: Neon.errorInk, fontSize: 14, height: 1.3)),
              ],
              const SizedBox(height: 22),
              GlowCta(
                label: _sent ? _t.setPassword : _t.sendCode,
                onPressed: _busy ? null : (_sent ? _reset : _send),
              ),
              if (_sent)
                TextButton(
                  onPressed: _busy ? null : _send,
                  child: Text(_t.sendCode),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
