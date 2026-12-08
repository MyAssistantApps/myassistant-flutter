import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/neon_tokens.dart';
import '../../services/app_feedback.dart';
import '../home/partner_app.dart';
import '../home/premium_photo_card.dart';
import 'gender_choice.dart';
import 'offers_service.dart';
import 'personal_opt_in.dart';
import 'store_choice_screen.dart';

/// ONE OFFER, ONE THING (owner, 2026-12-07: "use the image for a full
/// card", like the bus cards). The same [PremiumPhotoCard] the buses use:
/// the item's photo full-bleed and its name on the photo. No label and no
/// store name on the front (owner, 2026-12-07); a tap opens the stores
/// that sell it ([StoreChoiceScreen]). Until the server has made the
/// photo, the store's colour and the item's kind fill the card instead.
class OfferCard extends StatelessWidget {
  const OfferCard({super.key, required this.offer, this.onOpen, this.aspectRatio = 4 / 3.4});
  final PartnerOffer offer;

  /// Test seam; by default the stores page opens (or, with no stores
  /// listed, the offer's tracked link).
  final Future<bool> Function(PartnerOffer offer)? onOpen;
  final double aspectRatio;

  /// Test seam: where a photo is read from.
  @visibleForTesting
  static ImageProvider Function(String url) imageFor = (url) => NetworkImage(url);

  static Color colorOf(PartnerOffer o) {
    final v = int.tryParse(o.merchantColor.replaceFirst('#', ''), radix: 16);
    return v == null ? Neon.violet : Color(0xFF000000 | v);
  }

  static IconData iconOf(String topic) => switch (topic) {
        'fashion' => Icons.checkroom_rounded,
        'beauty' => Icons.face_retouching_natural_rounded,
        'electronics' => Icons.devices_rounded,
        'home' => Icons.chair_rounded,
        'groceries' || 'food' => Icons.shopping_basket_rounded,
        'travel' => Icons.flight_takeoff_rounded,
        'movies' => Icons.local_activity_rounded,
        'gifts' => Icons.card_giftcard_rounded,
        'books' => Icons.menu_book_rounded,
        'sports' => Icons.sports_cricket_rounded,
        'vehicles' => Icons.two_wheeler_rounded,
        _ => Icons.local_offer_rounded,
      };

  Future<void> _open(BuildContext context) async {
    HapticFeedback.selectionClick();
    if (offer.asksForGender) {
      await GenderChoice.pick(context);
      return;
    }
    // The card that turns Personalised Offers on: the notice, then a yes.
    if (offer.asksToTurnOn) {
      await PersonalOptIn.ask(context);
      return;
    }
    if (onOpen == null && offer.stores.isNotEmpty) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StoreChoiceScreen(offer: offer)));
      return;
    }
    final ok = await (onOpen ?? (o) => openTrackedPath(o.goPath))(offer);
    if (!ok && context.mounted) {
      AppFeedback.show('Unable to open ${offer.merchantName}. Please try again.',
          context: context, tone: FeedbackTone.error);
    }
  }

  /// Behind the photo, and in its place until it exists: the store's own
  /// colour with the item's kind drawn large.
  Widget _fallback() {
    final c = colorOf(offer);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: Neon.tile(c)),
      child: Align(
        alignment: const Alignment(0.75, -0.15),
        child: Icon(
            offer.asksForGender
                ? Icons.wc_rounded
                : offer.asksToTurnOn
                    ? Icons.auto_awesome_rounded
                    : iconOf(offer.topic),
            size: 150,
            color: Neon.onTile(c).withValues(alpha: 0.22)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final url = offer.imageUrl;
    return PremiumPhotoCard(
      image: url == null ? null : imageFor(url),
      // A men's or women's pick before its own photo exists: the Try Now
      // model photo of the same gender, never the other one's.
      photo: url == null && offer.topic == 'fashion' && offer.gender != 'u'
          ? 'assets/tryon/clothes_${offer.gender == 'm' ? 'men' : 'women'}.png'
          : null,
      fallback: _fallback(),
      aspectRatio: aspectRatio,
      headline: offer.title,
      line: offer.reason,
      footer: offer.cashback ? const _Cashback() : null,
      onTap: () => _open(context),
    );
  }
}

class _Cashback extends StatelessWidget {
  const _Cashback();

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(Icons.savings_rounded, size: 16, color: Colors.white.withValues(alpha: 0.9)),
        const SizedBox(width: 6),
        Flexible(
          child: Text('Cashback available',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: NeonType.manrope(12.5, FontWeight.w700).copyWith(color: Colors.white.withValues(alpha: 0.9))),
        ),
      ]);
}
