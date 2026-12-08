import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/app_feedback.dart';
import 'offers_service.dart';

/// TURNING PERSONALISED OFFERS ON, KNOWINGLY (2026-12-08, the DPDP Act).
///
/// It is off until the person says yes. The card on Home and the one under
/// See All both come here: the notice is shown as the server words it (what
/// is learnt, what a store and an affiliate network are told), and the yes
/// is recorded against that notice's version. "Not Now" changes nothing.
class PersonalOptIn {
  PersonalOptIn._();

  /// Said when the server sent no notice text (an older server).
  static const fallbackNotice =
      'While this is on, we learn what you are shopping for from what you ask the assistant and add to your '
      'shopping list, and use it to choose offers for you. You can turn it off at any time, which deletes '
      'what was learned.';

  static String noticeOf(OffersSummary? s) {
    final said = s?.noticeBody ?? '';
    return said.isEmpty ? fallbackNotice : said;
  }

  /// Shows the notice; on "Turn On" saves the choice. True when it is on.
  static Future<bool> ask(BuildContext context, {OffersService? offers, String source = 'for_you'}) async {
    final service = offers ?? OffersService.instance;
    final summary = service.current.value;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Turn On Personalised Offers?'),
        content: SingleChildScrollView(child: Text(noticeOf(summary))),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Not Now')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Turn On')),
        ],
      ),
    );
    if (yes != true) return false;
    HapticFeedback.selectionClick();
    final err = await service.setPersonal(true, noticeVersion: summary?.noticeVersion ?? '', source: source);
    if (context.mounted) {
      AppFeedback.show(err ?? 'Personalised Offers is on.',
          context: context, tone: err == null ? FeedbackTone.success : FeedbackTone.error);
    }
    return err == null;
  }
}
