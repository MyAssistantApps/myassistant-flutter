import 'package:flutter/material.dart';

import '../pricecompare/price_models.dart';
import '../wallet/wallet_service.dart';
import 'poster_share.dart';

/// "I SAVED ₹X" TO WHATSAPP, ONE TAP (growth, 2026-12). Goes under the
/// "You save" line of a price comparison. Shows nothing when there is no
/// saving. The poster carries the saving; the caption the AIRA invite
/// link with this user's code, when the Wallet has one.
class SavingsShareButton extends StatelessWidget {
  const SavingsShareButton({super.key, required this.result, this.share, this.invite});

  final PriceResult result;

  /// Test seam: defaults to [PosterShare.instance].
  final PosterShare? share;

  /// Test seam: defaults to the Wallet's last summary.
  final WalletInvite? invite;

  /// The caption (also used when no poster can be made).
  static String textFor(PriceResult r, {WalletInvite? invite}) {
    final low = r.lowest;
    final name = r.product.isNotEmpty ? r.product : r.query;
    final buf = StringBuffer('I saved ${rupees(r.saving)} on $name');
    if (low != null) buf.write(': ${rupees(low.price)} on ${low.store}');
    final high = r.highest;
    if (high != null && high.store != low?.store) buf.write(' instead of ${rupees(high.price)} on ${high.store}');
    buf.write('. Compared in seconds with AIRA, my personal AI assistant.');
    final inv = invite ?? WalletService.instance.summary.value?.invite;
    if (inv != null && inv.code.isNotEmpty) {
      buf.write(' Use my invite code ${inv.code} for free credits.');
      if (inv.link.isNotEmpty) buf.write('\n${inv.linkWithCode}');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final r = result;
    if (r.saving <= 0) return const SizedBox.shrink();
    final low = r.lowest;
    return Align(
      alignment: Alignment.centerLeft,
      child: WhatsAppShareButton(
        label: 'Share Saving on WhatsApp',
        share: share,
        text: () => textFor(r, invite: invite),
        poster: () => SharePoster.save(
          name: 'aira_saving',
          headline: 'I saved',
          big: rupees(r.saving),
          sub: [
            r.product.isNotEmpty ? r.product : r.query,
            if (low != null) 'on ${low.store}',
          ].join(' '),
          footer: 'Compared with AIRA',
        ),
      ),
    );
  }
}
