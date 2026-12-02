// REGISTRATION IS ONE TAP FIRST (owner, 2026-12-02): Google leads, the
// email form opens only when asked for.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/screens/auth/auth_screen.dart';

void main() {
  testWidgets('Google is the first way in; the email form is folded until asked for', (tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    expect(find.text('Meet Your Assistant'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Continue with Email'), findsOneWidget);
    final google = tester.getTopLeft(find.text('Continue with Google')).dy;
    final email = tester.getTopLeft(find.text('Continue with Email')).dy;
    expect(google < email, isTrue);

    await tester.tap(find.text('Continue with Email'));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Email'), findsNothing);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    await tester.tap(find.text('New to MyAssistant? Create Account'));
    await tester.pumpAndSettle();
    expect(find.text('Create Your Account'), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    // The agreement to the terms is still shown before any account exists.
    expect(find.textContaining('By continuing you agree', findRichText: true), findsOneWidget);
  });
}
