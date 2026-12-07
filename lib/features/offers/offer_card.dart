import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/neon_tokens.dart';
import '../../services/app_feedback.dart';
import '../home/partner_app.dart';
import 'offers_service.dart';

/// ONE OFFER, ONE THING (owner, 2026-12-07). The card is the item the user
/// wants ("Running Shoes"), lit in the store's own colour, with where it
/// opens and why it is shown. It is always marked Partner Offer.
/// Home's sliding row and the Offers screen use this same card.
class OfferCard extends StatelessWidget {
  const OfferCard({super.key, required this.offer, this.onOpen, this.height = 150});
  final PartnerOffer offer;

  /// Test seam: where a photo is read from.
  @visibleForTesting
  static ImageProvider Function(String url) imageFor = (url) => NetworkImage(url);

  /// Test seam; by default the offer's tracked link opens.
  final Future<bool> Function(PartnerOffer offer)? onOpen;
  final double height;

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
    final ok = await (onOpen ?? (o) => openTrackedPath(o.goPath))(offer);
    if (!ok && context.mounted) {
      AppFeedback.show('Unable to open ${offer.merchantName}. Please try again.',
          context: context, tone: FeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = colorOf(offer);
    final ink = Neon.onTile(c);
    final soft = ink.withValues(alpha: 0.78);
    return Semantics(
      button: true,
      label: '${offer.label}: ${offer.title}, ${offer.body}',
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Neon.rCard)),
        child: InkWell(
          borderRadius: BorderRadius.circular(Neon.rCard),
          onTap: () => _open(context),
          child: Ink(
            height: height,
            decoration: BoxDecoration(
              gradient: Neon.tile(c),
              borderRadius: BorderRadius.circular(Neon.rCard),
            ),
            child: Stack(clipBehavior: Clip.none, children: [
              // The item's kind, large and faint, until there is a photo.
              if (offer.imageUrl == null)
                Positioned(
                  right: -14,
                  bottom: -18,
                  child: Icon(iconOf(offer.topic), size: 132, color: ink.withValues(alpha: 0.13)),
                ),
              if (offer.imageUrl != null) _photo(offer.imageUrl!, c),
              Padding(
                padding: EdgeInsets.fromLTRB(
                    Neon.s5, Neon.s4, offer.imageUrl != null ? height * 0.78 + Neon.s4 : Neon.s5, Neon.s4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(child: _Tag(offer.label, ink: ink)),
                    if (offer.cashback) ...[const SizedBox(width: 6), Flexible(child: _Tag('Cashback', ink: ink))],
                    if (offer.imageUrl == null) const SizedBox(width: 40),
                  ]),
                  const Spacer(),
                  Text(offer.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NeonType.manrope(22, FontWeight.w800).copyWith(color: ink, height: 1.15)),
                  const SizedBox(height: 2),
                  Text(offer.reason.isNotEmpty ? offer.reason : offer.body,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: NeonType.manrope(13, FontWeight.w500).copyWith(color: soft)),
                  const SizedBox(height: Neon.s3),
                  Row(children: [
                    Expanded(
                      child: Text(offer.body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: NeonType.manrope(13, FontWeight.w700).copyWith(color: ink)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(100)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('Shop', style: NeonType.manrope(13, FontWeight.w800).copyWith(color: c)),
                        const SizedBox(width: 2),
                        Icon(Icons.arrow_forward_rounded, size: 15, color: c),
                      ]),
                    ),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

extension on OfferCard {
  /// THE PHOTO (owner, 2026-12-07: "an actual image of a shoe"): the item
  /// on a white tile at the card's right. The icon stays behind it until
  /// the picture loads, and in its place if it never does.
  Widget _photo(String url, Color c) {
    final side = height * 0.78;
    return Positioned(
      right: Neon.s3,
      top: (height - side) / 2,
      width: side,
      height: side,
      child: Semantics(
        image: true,
        label: 'Representative image of ${offer.title}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Neon.rInner),
          child: Image(
            image: OfferCard.imageFor(url),
            fit: BoxFit.cover,
            frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
              opacity: sync || frame != null ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: child,
            ),
            errorBuilder: (context, _, __) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {required this.ink});
  final String text;
  final Color ink;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: ink.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(100),
          border: Border.all(color: ink.withValues(alpha: 0.28)),
        ),
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: NeonType.manrope(11, FontWeight.w700).copyWith(color: ink, letterSpacing: 0.2)),
      );
}
