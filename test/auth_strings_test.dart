import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/screens/auth/auth_strings.dart';

/// The sign-in screen in the user's language (2026-12-12).
void main() {
  test('a language code picks its strings; anything else is English', () {
    expect(AuthStrings.of('kn').code, 'kn');
    expect(AuthStrings.of('hi-IN').code, 'hi');
    expect(AuthStrings.of('ta_IN').code, 'ta');
    expect(AuthStrings.of('fr').code, 'en');
    expect(AuthStrings.of(null).code, 'en');
    expect(AuthStrings.of('').code, 'en');
  });

  test('every language fills every string and keeps both links', () {
    for (final s in AuthStrings.all) {
      final all = [
        s.nativeName, s.meetTitle, s.createTitle, s.welcomeBack, s.oneTap, s.tagline,
        s.signInToContinue, s.continueGoogle, s.orContinueWith, s.continueEmail,
        s.fullName, s.enterName, s.male, s.female, s.other, s.email, s.invalidEmail,
        s.password, s.showPassword, s.hidePassword, s.enterPassword, s.min8,
        s.createAccount, s.signIn, s.signingIn, s.haveAccount, s.newHere,
        s.signedOut, s.unexpected, s.acceptTerms,
        s.forgotPassword, s.resetTitle, s.resetIntro, s.sendCode, s.code6, s.newPassword, s.setPassword, s.resetDone,
        s.consent.first, s.consent.second, s.byContinuing.first, s.byContinuing.second,
      ];
      for (final t in all) {
        expect(t.trim(), isNotEmpty, reason: s.code);
      }
      expect(s.min8, contains('8'), reason: s.code);
    }
    expect(AuthStrings.all.map((s) => s.code).toSet().length, AuthStrings.all.length);
  });

  test('English reads exactly as before', () {
    expect(AuthStrings.en.consent.plain,
        'I have read and accept the Terms & Conditions and the Privacy Policy.');
    expect(AuthStrings.en.byContinuing.plain,
        'By continuing you agree to our Terms and Privacy Policy.');
  });
}
