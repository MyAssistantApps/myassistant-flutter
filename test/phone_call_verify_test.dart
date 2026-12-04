import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:myassistant/screens/auth/phone_verify_screen.dart';
import 'package:myassistant/services/auth_service.dart';
import 'package:myassistant/services/phone_verify_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoSim implements SimNumberPort {
  @override
  Future<bool> supported() async => false;
  @override
  Future<SimNumberResult> verify() async => const SimNumberResult.failed('unsupported');
}

void main() {
  final posts = <(String, Map<String, dynamic>)>[];
  var refreshed = 0;

  PhoneVerifyService svc({bool call = true, bool typed = false, int codeStatus = 200, String? channel, List<String>? channels}) =>
      PhoneVerifyService(
        sim: _NoSim(),
        getJson: (_) async => {
          'sim': true, 'call': call, 'typed': typed,
          if (channel != null) 'channel': channel,
          if (channels != null) 'channels': channels,
        },
        post: (path, body) async {
          posts.add((path, body));
          if (path == '/phone/call-verify' && body['code'] != '482913') {
            return http.Response(jsonEncode({'error': 'The code is incorrect. 4 attempts remaining.'}), 400);
          }
          if (path == '/phone/call-code' && channel != null) {
            return http.Response(jsonEncode({'ok': true, 'channel': body['via'] ?? channel}), codeStatus);
          }
          return http.Response(jsonEncode({'ok': true}), codeStatus);
        },
        refreshUser: () async => refreshed++,
      );

  setUp(() {
    posts.clear();
    refreshed = 0;
  });

  test('methods: the call is offered when the server says so', () async {
    final m = await svc().methods();
    expect(m.call, isTrue);
    expect(m.sim, isFalse, reason: 'no SIM support on this phone');
  });

  test('requestCall posts the number; the right code registers it', () async {
    final s = svc();
    expect(await s.requestCall('+919845012345'), isNull);
    expect(posts.single.$1, '/phone/call-code');
    expect(await s.verifyCallCode('+919845012345', '000000'), contains('is incorrect'));
    expect(refreshed, 0);
    expect(await s.verifyCallCode('+919845012345', '482913'), isNull);
    expect(refreshed, 1);
  });

  test('a number taken by another account says so', () async {
    expect(await svc(codeStatus: 409).requestCall('+919845012345'), contains('already registered'));
  });

  testWidgets('the screen: number → call → code → verified', (t) async {
    final s = svc();
    await t.pumpWidget(MaterialApp(home: PhoneVerifyScreen(service: s)));
    await t.pumpAndSettle();
    expect(find.text('Request Code by Call'), findsOneWidget);
    expect(find.textContaining('Testing:'), findsNothing, reason: 'typed path hidden when the server has it off');

    await t.enterText(find.byType(TextField).at(1), '9845012345');
    await t.tap(find.text('Request Code by Call'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('Calling +919845012345 now'), findsOneWidget);
    expect(find.text('6-Digit Code'), findsOneWidget);
    expect(find.textContaining('Call Again in'), findsOneWidget);

    await t.enterText(find.byType(TextField).first, '482913');
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(posts.last.$1, '/phone/call-verify');
    expect(posts.last.$2['code'], '482913');
    expect(refreshed, 1);
    // Let the cooldown timer finish so the test ends clean.
    await t.pump(const Duration(seconds: 46));
  });

  test('methods: an older server that does not say how means a call', () async {
    expect((await svc().methods()).byWhatsApp, isFalse);
    expect((await svc(channel: 'whatsapp').methods()).byWhatsApp, isTrue);
  });

  testWidgets('the screen: a code by WhatsApp says WhatsApp, never a call', (t) async {
    final s = svc(channel: 'whatsapp');
    await t.pumpWidget(MaterialApp(home: PhoneVerifyScreen(service: s)));
    await t.pumpAndSettle();
    expect(find.text('Send Code on WhatsApp'), findsOneWidget);
    expect(find.text('Request Code by Call'), findsNothing);
    expect(find.textContaining('on WhatsApp'), findsWidgets);

    await t.enterText(find.byType(TextField).at(1), '9845012345');
    await t.tap(find.text('Send Code on WhatsApp'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(posts.last.$1, '/phone/call-code');
    expect(find.textContaining('was sent to +919845012345 on WhatsApp'), findsOneWidget);
    expect(find.textContaining('Send Again in'), findsOneWidget);
    expect(find.textContaining('Calling'), findsNothing);
    await t.pump(const Duration(seconds: 46));
  });

  testWidgets('the screen: not on WhatsApp, the code can come by SMS instead', (t) async {
    final s = svc(channel: 'whatsapp', channels: ['whatsapp', 'sms']);
    await t.pumpWidget(MaterialApp(home: PhoneVerifyScreen(service: s)));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).at(1), '9845012345');
    await t.tap(find.text('Send Code on WhatsApp'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('Send by SMS Instead'), findsOneWidget);
    // Offered after 15 seconds, when a WhatsApp message would have arrived.
    await t.tap(find.text('Send by SMS Instead'));
    await t.pump();
    expect(posts.where((p) => p.$1 == '/phone/call-code').length, 1, reason: 'not yet');
    await t.pump(const Duration(seconds: 16));
    await t.tap(find.text('Send by SMS Instead'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    expect(posts.last.$2['via'], 'sms');
    expect(find.textContaining('was sent to +919845012345 by SMS'), findsOneWidget);
    expect(find.text('Send by SMS Instead'), findsNothing);
    await t.pump(const Duration(seconds: 46));
  });

  group('skip verification (testing)', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      PhoneGateSkip.active.value = false;
    });

    testWidgets('with no number entered, the app opens without one', (t) async {
      await t.pumpWidget(MaterialApp(home: PhoneVerifyScreen(service: svc(typed: true))));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Skip Verification'));
      await t.tap(find.text('Skip Verification'));
      await t.pumpAndSettle();
      expect(PhoneGateSkip.active.value, isTrue);
      expect(posts.single.$1, '/phone/skip', reason: 'remembered on the account; no number is claimed');
      expect(refreshed, 1);
      expect((await SharedPreferences.getInstance()).getBool(PhoneGateSkip.prefKey), isTrue);
    });

    testWidgets('with a number entered, that number is claimed as before', (t) async {
      await t.pumpWidget(MaterialApp(home: PhoneVerifyScreen(service: svc(typed: true))));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).at(1), '9845012345');
      await t.ensureVisible(find.text('Skip Verification'));
      await t.tap(find.text('Skip Verification'));
      await t.pumpAndSettle();
      expect(posts.single.$1, '/phone/dev-verify');
      expect(posts.single.$2['phone'], '+919845012345');
      expect(PhoneGateSkip.active.value, isFalse);
    });

    testWidgets('not offered when the server has the testing switch off', (t) async {
      await t.pumpWidget(MaterialApp(home: PhoneVerifyScreen(service: svc())));
      await t.pumpAndSettle();
      expect(find.text('Skip Verification'), findsNothing);
    });

    test('an earlier skip lapses once the server stops allowing it', () async {
      SharedPreferences.setMockInitialValues({PhoneGateSkip.prefKey: true});
      await PhoneGateSkip.restore(service: svc(typed: true));
      expect(PhoneGateSkip.active.value, isTrue);
      await PhoneGateSkip.restore(service: svc(typed: false));
      expect(PhoneGateSkip.active.value, isFalse);
      expect((await SharedPreferences.getInstance()).getBool(PhoneGateSkip.prefKey), isNull);
    });
  });

  test('an account that skipped the number step reports it', () {
    final u = AppUser.fromJson({'id': 7, 'provider': 'google', 'phoneVerified': false, 'phoneSkipped': true});
    expect(u.phoneSkipped, isTrue);
    expect(u.copyWith(persona: 'personal').phoneSkipped, isTrue);
    expect(AppUser.fromJson({'id': 8, 'provider': 'google'}).phoneSkipped, isFalse);
  });
}
