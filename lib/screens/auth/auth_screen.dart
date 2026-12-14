import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../design/neon_tokens.dart';
import '../../design/motion.dart';
import '../../design/neon_widgets.dart';
import '../../services/api_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/glow_cta.dart';
import 'auth_strings.dart';
import 'forgot_password_screen.dart';

/// First screen of the app when signed out.
///
/// Deliberately STANDARD: a plain ground, a left-aligned headline, theme
/// text fields, one solid primary button. No parallax, no glass, no
/// gradients — trust is built by looking like every serious product the
/// user already signs into, not by decoration.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _isSignUp = false;

  /// The email form is open (it starts folded: Google is one tap).
  bool _emailOpen = false;
  String? _gender; 
  bool _busy = false;
  bool _obscure = true;

  /// The screen's language: the phone's, or the one picked here (kept).
  static const _langKey = 'auth_language';
  AuthStrings _t = AuthStrings.fromPhone();

  /// Explicit consent for account creation — the checkbox must be ticked
  /// before Create account works. Sign-IN keeps the lighter "by
  /// continuing" line; the box guards REGISTRATION.
  bool _agree = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Arrived here because the session ended, not by choice: say so kindly.
    if (AuthService.instance.sessionEnded) _error = _t.signedOut;
    SharedPreferences.getInstance().then((p) {
      final saved = p.getString(_langKey);
      if (saved == null || !mounted) return;
      final t = AuthStrings.of(saved);
      setState(() {
        if (_error == _t.signedOut) _error = t.signedOut;
        _t = t;
      });
    }).catchError((Object _) {});
  }

  void _pickLanguage(AuthStrings t) {
    setState(() {
      if (_error == _t.signedOut) {
        _error = t.signedOut;
      } else if (_error == _t.acceptTerms) {
        _error = t.acceptTerms;
      } else if (_error == _t.unexpected) {
        _error = t.unexpected;
      }
      _t = t;
    });
    SharedPreferences.getInstance().then((p) => p.setString(_langKey, t.code)).catchError((Object _) => false);
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      HapticFeedback.lightImpact();
      // Success: AuthGate rebuilds via AuthService listener — nothing to do.
    } on AuthException catch (e) {
      // An empty message = the user backed out of a sign-in sheet.
      setState(() => _error = e.message.isEmpty ? null : e.message);
    } catch (_) {
      setState(() => _error = _t.unexpected);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Forgot password (2026-12-14): a code to the account's verified phone.
  void _forgotPassword() {
    Navigator.of(context).push(MaterialPageRoute<bool>(
        builder: (_) => ForgotPasswordScreen(strings: _t, email: _email.text.trim())));
  }

  void _submitEmail() {
    if (!_formKey.currentState!.validate()) return;
    if (_isSignUp && !_agree) {
      setState(() => _error = _t.acceptTerms);
      return;
    }
    final auth = AuthService.instance;
    _run(() => _isSignUp
        ? auth.signUp(
            email: _email.text.trim(),
            password: _password.text,
            name: _name.text.trim().isEmpty ? null : _name.text.trim(),
            gender: _gender,
          )
        : auth.logIn(email: _email.text.trim(), password: _password.text));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;

    // Under Home's sky from the very first page (2026-09-30).
    return NeonScaffold(
      body: SafeArea(
        child: Stack(children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 40, 24, 28),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // The lit brand mark (2026-09-30; it was a flat white
                      // square). Align keeps it 54px — the stretched column
                      // would inflate it.
                      Row(
                        children: [
                          const BrandMark(),
                          const Spacer(),
                          PopupMenuButton<AuthStrings>(
                            tooltip: 'Language',
                            initialValue: _t,
                            onSelected: _busy ? null : _pickLanguage,
                            itemBuilder: (_) => [
                              for (final t in AuthStrings.all)
                                PopupMenuItem(value: t, child: Text(t.nativeName)),
                            ],
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.translate_rounded, size: 18, color: Neon.textLo),
                                  const SizedBox(width: 6),
                                  Text(_t.nativeName,
                                      style: TextStyle(color: Neon.textLo, fontSize: NeonType.footnote)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text(
                        !_emailOpen
                            ? _t.meetTitle
                            : (_isSignUp ? _t.createTitle : _t.welcomeBack),
                        style: GoogleFonts.interTight(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: Neon.textHi,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        !_emailOpen
                            ? _t.oneTap
                            : (_isSignUp
                                ? _t.tagline
                                : _t.signInToContinue),
                        style: TextStyle(
                            color: Neon.textLo, fontSize: 15, height: 1.4),
                      ),
                      const SizedBox(height: 28),

                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _run(AuthService.instance.signInWithGoogle),
                        icon: const _GoogleG(),
                        label: Text(_t.continueGoogle),
                        // Secondary: the theme's rim on the raised surface;
                        // the G keeps Google's own blue.
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Neon.surface,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                      if (auth.appleAvailable) ...[
                        const SizedBox(height: 10),
                        SignInWithAppleButton(
                          onPressed: () {
                            if (!_busy) {
                              _run(AuthService.instance.signInWithApple);
                            }
                          },
                          height: 48,
                          style: SignInWithAppleButtonStyle.white,
                        ),
                      ],

                      const SizedBox(height: 24),
                      Row(
                        children: [
                          const Expanded(child: Divider()),
                          // 2026-09-30 visual QA: a loose Flexible(flex: 3)
                          // left its unused share empty at the end, so the
                          // words sat left of centre and the right rule
                          // stopped short. Capped instead of flexed.
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 240),
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              child: Text(_t.orContinueWith,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: Neon.textLo,
                                      fontSize: NeonType.footnote)),
                            ),
                          ),
                          const Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 18),

                      // EMAIL IS THE SECOND WAY IN (owner, 2026-12-02: "make the
                      // process much easier so that he will register quickly"). One
                      // tap with Google comes first; the form opens only when asked.
                      if (!_emailOpen)
                        OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _emailOpen = true),
                          icon: const Icon(Icons.mail_outline_rounded, size: 20),
                          label: Text(_t.continueEmail),
                          style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14)),
                        ),
                      Collapse(
                        open: _emailOpen,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                      // The app's own expand (Collapse, Motion tokens; it
                      // was a raw 200 ms AnimatedSize), and still with
                      // "Remove animations" on.
                      Collapse(
                        open: _isSignUp,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _name,
                              textInputAction: TextInputAction.next,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                labelText: _t.fullName,
                                prefixIcon: const Icon(Icons.person_outline_rounded),
                              ),
                              // Mandatory: the assistant addresses the
                              // user by name everywhere; a nameless
                              // account reads broken from minute one.
                              validator: (v) =>
                                  (v == null || v.trim().length < 2)
                                      ? _t.enterName
                                      : null,
                            ),
                            const SizedBox(height: 14),
                            // Gender — personalizes the assistant.
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final g in [
                                  ('male', _t.male, Icons.male_rounded),
                                  ('female', _t.female, Icons.female_rounded),
                                  ('other', _t.other, Icons.transgender_rounded),
                                ])
                                  ChoiceChip(
                                    avatar: Icon(g.$3,
                                        size: 16,
                                        color: _gender == g.$1
                                            ? Neon.violet
                                            : Neon.textLo),
                                    label: Text(g.$2),
                                    selected: _gender == g.$1,
                                    // The theme's chip: lit rim when
                                    // chosen (2026-09-30).
                                    labelStyle: TextStyle(
                                        fontWeight: _gender == g.$1
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: _gender == g.$1
                                            ? Neon.textHi
                                            : Neon.textLo),
                                    showCheckmark: false,
                                    onSelected: (_) => setState(() => _gender =
                                        _gender == g.$1 ? null : g.$1),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                          ],
                        ),
                      ),
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.email],
                        decoration: InputDecoration(
                          labelText: _t.email,
                          prefixIcon: const Icon(Icons.alternate_email_rounded),
                        ),
                        validator: (v) {
                          final t = (v ?? '').trim();
                          if (t.isEmpty ||
                              !t.contains('@') ||
                              !t.contains('.')) {
                            return _t.invalidEmail;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _password,
                        obscureText: _obscure,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) => _busy ? null : _submitEmail(),
                        decoration: InputDecoration(
                          labelText: _t.password,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip:
                                _obscure ? _t.showPassword : _t.hidePassword,
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                            icon: Icon(_obscure
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined),
                          ),
                        ),
                        validator: (v) {
                          if ((v ?? '').isEmpty) return _t.enterPassword;
                          if (_isSignUp && v!.length < 8) {
                            return _t.min8;
                          }
                          return null;
                        },
                      ),
                      if (!_isSignUp)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _busy ? null : _forgotPassword,
                            child: Text(_t.forgotPassword),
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
                      // REGISTRATION CONSENT — an explicit box to tick,
                      // with both documents one tap away.
                      if (_isSignUp) ...[
                        const SizedBox(height: 16),
                        InkWell(
                          onTap: () => setState(() {
                            _agree = !_agree;
                            if (_agree) _error = null;
                          }),
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                height: 24,
                                // The theme's checkbox (2026-09-30).
                                child: Checkbox(
                                  value: _agree,
                                  onChanged: (v) => setState(() {
                                    _agree = v ?? false;
                                    if (_agree) _error = null;
                                  }),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    text: _t.consent.before,
                                    style: TextStyle(
                                        color: Neon.textLo,
                                        fontSize: 13,
                                        height: 1.45),
                                    children: [
                                      TextSpan(
                                        text: _t.consent.first,
                                        style: TextStyle(
                                            color: Neon.textHi,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline),
                                        recognizer: TapGestureRecognizer()
                                          ..onTap = () => launchUrl(
                                              Uri.parse(
                                                  '${ApiService.baseUrl}/legal/terms'),
                                              mode: LaunchMode
                                                  .externalApplication),
                                      ),
                                      TextSpan(text: _t.consent.middle),
                                      TextSpan(
                                        text: _t.consent.second,
                                        style: TextStyle(
                                            color: Neon.textHi,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline),
                                        recognizer: TapGestureRecognizer()
                                          ..onTap = () => launchUrl(
                                              Uri.parse(
                                                  '${ApiService.baseUrl}/legal/privacy'),
                                              mode: LaunchMode
                                                  .externalApplication),
                                      ),
                                      TextSpan(text: _t.consent.after),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      GlowCta(
                        label: _isSignUp ? _t.createAccount : _t.signIn,
                        busy: _busy,
                        busyLabel: _t.signingIn,
                        onPressed: _submitEmail,
                      ),

                      const SizedBox(height: 20),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _isSignUp = !_isSignUp;
                                  _error = null;
                                }),
                        child: Text(
                          _isSignUp
                              ? _t.haveAccount
                              : _t.newHere,
                        ),
                      ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      // Consent by continuing — the standard store pattern:
                      // shown BEFORE any account exists, both documents one
                      // tap away.
                      Text.rich(
                        TextSpan(
                          text: _t.byContinuing.before,
                          style: TextStyle(
                            color: Neon.textLo,
                            fontSize: NeonType.caption,
                            height: 1.5,
                          ),
                          children: [
                            TextSpan(
                              text: _t.byContinuing.first,
                              style: TextStyle(
                                  color: Neon.textHi,
                                  decoration: TextDecoration.underline),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => launchUrl(
                                    Uri.parse(
                                        '${ApiService.baseUrl}/legal/terms'),
                                    mode: LaunchMode.externalApplication),
                            ),
                            TextSpan(text: _t.byContinuing.middle),
                            TextSpan(
                              text: _t.byContinuing.second,
                              style: TextStyle(
                                  color: Neon.textHi,
                                  decoration: TextDecoration.underline),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => launchUrl(
                                    Uri.parse(
                                        '${ApiService.baseUrl}/legal/privacy'),
                                    mode: LaunchMode.externalApplication),
                            ),
                            TextSpan(text: _t.byContinuing.after),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Google's "G" in its four colours, drawn here so no image file is
/// shipped (owner, 2026-12-02: the real mark, not a typed letter).
class _GoogleG extends StatelessWidget {
  const _GoogleG();

  @override
  Widget build(BuildContext context) => const SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(painter: GoogleGPainter()));
}

@visibleForTesting
class GoogleGPainter extends CustomPainter {
  const GoogleGPainter();

  // (start, sweep, colour) in degrees, clockwise from 3 o'clock: blue from
  // the bar down, green along the bottom, yellow up the left, red across
  // the top, stopping short of the bar to leave the G's opening.
  static const arcs = <(double, double, int)>[
    (0, 45, 0xFF4285F4),
    (45, 100, 0xFF34A853),
    (145, 60, 0xFFFBBC05),
    (205, 110, 0xFFEA4335),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.shortestSide;
    final stroke = w * 0.2;
    final rect = Rect.fromCircle(
        center: size.center(Offset.zero), radius: (w - stroke) / 2);
    const rad = 3.141592653589793 / 180;
    for (final (start, sweep, color) in arcs) {
      canvas.drawArc(
          rect,
          start * rad,
          sweep * rad,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = Color(color));
    }
    // The bar: from the centre to the right edge.
    canvas.drawRect(
        Rect.fromLTWH(w / 2, w / 2 - stroke / 2, w / 2, stroke),
        Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
