// BUSINESS RULES (owner, 2026-12-08): the phone step is optional at
// sign-up ("Not Now"), and the plan pages show the new allowances.
import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/premium/premium_plans.dart';
import 'package:myassistant/services/phone_verify_service.dart';

class _NoSim implements SimNumberPort {
  @override
  Future<bool> supported() async => false;
  @override
  Future<SimNumberResult> verify() async => const SimNumberResult.failed('unsupported');
}

PhoneVerifyService _svc(Map<String, dynamic> server) =>
    PhoneVerifyService(sim: _NoSim(), getJson: (_) async => server, refreshUser: () async {});

void main() {
  test('the server says the number can be added later: Not Now is offered', () async {
    final m = await _svc({'sim': false, 'call': true, 'typed': false, 'skip': true}).methods();
    expect(m.skip, isTrue);
    expect(m.typed, isFalse);
    expect(m.canSkip, isTrue);
  });

  test('an older server that does not say keeps the step (only the testing switch skips it)', () async {
    final old = await _svc({'sim': false, 'call': true, 'typed': false}).methods();
    expect(old.canSkip, isFalse);
    final testing = await _svc({'sim': false, 'call': true, 'typed': true}).methods();
    expect(testing.canSkip, isTrue);
  });

  test('plans show the new monthly and daily credits; prices are unchanged', () {
    final p = {for (final x in premiumPlans) x.id: x};
    expect([p['plus']!.monthly, p['plus']!.credits], [199, 2000]);
    expect([p['pro']!.monthly, p['pro']!.credits], [499, 5500]);
    expect([p['professional']!.monthly, p['professional']!.credits], [1499, 17000]);
    expect(p['plus']!.includes, contains('2,000 credits every month, plus 20 every day'));
    expect(p['pro']!.includes.last, startsWith('5,500 credits every month, plus 30 every day'));
    expect(p['professional']!.includes.last, startsWith('17,000 credits every month, plus 50 every day'));
  });
}
