import 'package:flutter_test/flutter_test.dart';
import 'package:myassistant/features/wallet/wallet_service.dart';
import 'package:myassistant/services/api_service.dart';

/// Out of credits (the server's 402): one notice with an Add Credits
/// button, whichever request was refused (2026-12-12).
void main() {
  test('a 402 from the chat path raises the Add Credits notice too', () {
    final heard = <String>[];
    final before = ApiService.onPaymentRequired;
    ApiService.onPaymentRequired = heard.add;
    try {
      expect(() => ApiService.checkQuota(402, '{"error":"You have used your credits for today."}'),
          throwsA(isA<QuotaExceeded>()));
      ApiService.checkQuota(200, '{}');
    } finally {
      ApiService.onPaymentRequired = before;
    }
    expect(heard, ['You have used your credits for today.']);
  });

  test('the notice is shown at most once in ten minutes', () {
    final shown = <String>[];
    final w = WalletService.instance..reset();
    final t0 = DateTime(2026, 12, 12, 10);
    w.onRefused('Out of credits.', show: shown.add, now: t0);
    w.onRefused('Out of credits.', show: shown.add, now: t0.add(const Duration(minutes: 5)));
    w.onRefused('Out of credits.', show: shown.add, now: t0.add(const Duration(minutes: 11)));
    expect(shown.length, 2);
    w.reset();
  });
}
