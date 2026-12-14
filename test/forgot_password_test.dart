// FORGOT PASSWORD (2026-12-14): a code to the account's verified phone, then
// a new password that signs in.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/screens/auth/auth_strings.dart';
import 'package:myassistant/screens/auth/forgot_password_screen.dart';
import 'package:myassistant/services/auth_service.dart';

class _FakeAuth implements AuthService {
  final asked = <String>[];
  final resets = <Map<String, String>>[];
  String? refuse;

  @override
  Future<String> requestPasswordReset(String email) async {
    asked.add(email);
    return 'If this email address has an account with a verified phone number, a 6-digit code is on its way to that number.';
  }

  @override
  Future<void> resetPassword({required String email, required String code, required String password}) async {
    if (refuse != null) throw AuthException(refuse!);
    resets.add({'email': email, 'code': code, 'password': password});
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _open(WidgetTester tester, _FakeAuth auth, {AuthStrings strings = AuthStrings.en}) async {
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<bool>(
              builder: (_) => ForgotPasswordScreen(strings: strings, email: 'asha@example.com', auth: auth))),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('send a code, then the code and a new password sign in and close the screen', (tester) async {
    final auth = _FakeAuth();
    await _open(tester, auth);
    expect(find.text('Reset Your Password'), findsOneWidget);
    expect(find.text('asha@example.com'), findsOneWidget, reason: 'the email typed on sign-in carries over');
    await tester.tap(find.text('Send Code'));
    await tester.pumpAndSettle();
    expect(auth.asked, ['asha@example.com']);
    expect(find.textContaining('a 6-digit code is on its way'), findsOneWidget);

    // A short code and a short password are refused before anything is sent.
    await tester.enterText(find.byKey(const ValueKey('reset-code')), '123');
    await tester.enterText(find.byKey(const ValueKey('reset-password')), 'short');
    await tester.tap(find.text('Set New Password'));
    await tester.pumpAndSettle();
    expect(auth.resets, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('reset-code')), '482913');
    await tester.enterText(find.byKey(const ValueKey('reset-password')), 'a-new-password');
    await tester.tap(find.text('Set New Password'));
    await tester.pumpAndSettle();
    expect(auth.resets, [
      {'email': 'asha@example.com', 'code': '482913', 'password': 'a-new-password'}
    ]);
    expect(find.byType(ForgotPasswordScreen), findsNothing);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a wrong code shows the server\'s words and stays open', (tester) async {
    final auth = _FakeAuth()..refuse = 'The code is not correct or has expired. Please request a new code.';
    await _open(tester, auth);
    await tester.tap(find.text('Send Code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reset-code')), '000000');
    await tester.enterText(find.byKey(const ValueKey('reset-password')), 'a-new-password');
    await tester.tap(find.text('Set New Password'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not correct or has expired'), findsOneWidget);
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets('the screen speaks the language chosen on sign-in', (tester) async {
    await _open(tester, _FakeAuth(), strings: AuthStrings.hi);
    expect(find.text(AuthStrings.hi.resetTitle), findsOneWidget);
    expect(find.text(AuthStrings.hi.sendCode), findsOneWidget);
  });
}
