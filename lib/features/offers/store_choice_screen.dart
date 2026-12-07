import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../services/app_feedback.dart';
import '../home/partner_app.dart';
import 'offer_card.dart';
import 'offers_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  WHERE TO BUY IT (owner, 2026-12-07: "instead of opening the website
///  directly, open another page in the app itself, with multiple options
///  of our affiliate links").
///
///  The item's photo, then every partner store that sells it, best first
///  (the server puts the ones that earn us a commission, and cashback
///  ones, at the top). Each opens a search for the item on that store,
///  through /go so our tracking is added.
/// ─────────────────────────────────────────────────────────────────────────
class StoreChoiceScreen extends StatelessWidget {
  const StoreChoiceScreen({super.key, required this.offer, this.openPath});
  final PartnerOffer offer;

  /// Test seam: opens a /go path.
  final Future<bool> Function(String path)? openPath;

  Future<void> _open(BuildContext context, OfferStore s) async {
    HapticFeedback.selectionClick();
    final ok = await (openPath ?? openTrackedPath)(s.goPath);
    if (!ok && context.mounted) {
      AppFeedback.show('Unable to open ${s.name}. Please try again.', context: context, tone: FeedbackTone.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeonScaffold(
      appBar: appleAppBar(context, offer.title),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          // The same full-photo card, without a tap of its own.
          IgnorePointer(child: OfferCard(offer: offer, aspectRatio: 1.25, onOpen: (_) async => true)),
          const GroupLabel('Choose a Store'),
          GroupedCard(children: [for (final s in offer.stores) _row(context, s)]),
          const SizedBox(height: 12),
          Text('Prices and offers are set by each store. We may earn a commission when you buy, at no extra cost to you.',
              style: TextStyle(color: Neon.textDim, fontSize: NeonType.caption, height: 1.45)),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, OfferStore s) {
    final what = offer.query.isNotEmpty ? offer.query : offer.title.toLowerCase();
    return AppleRow(
      leading: _Logo(store: s),
      title: s.name,
      subtitle: s.cashback ? 'Cashback available' : (s.target.isEmpty ? 'Open ${s.name}' : 'Search for $what'),
      trailing: Icon(Icons.arrow_outward_rounded, color: Neon.textLo),
      onTap: () => _open(context, s),
    );
  }
}

/// The store's own app icon (assets/brands), or its initial in its colour.
class _Logo extends StatelessWidget {
  const _Logo({required this.store});
  final OfferStore store;

  @override
  Widget build(BuildContext context) {
    final v = int.tryParse(store.color.replaceFirst('#', ''), radix: 16);
    final c = v == null ? Neon.violet : Color(0xFF000000 | v);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Neon.rTile),
      child: SizedBox(
        width: 40,
        height: 40,
        child: Image.asset('assets/brands/${store.id}.png',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => ColoredBox(
                  color: c,
                  child: Center(
                    child: Text(store.name.isEmpty ? '?' : store.name.substring(0, 1),
                        style: NeonType.manrope(16, FontWeight.w800).copyWith(color: Neon.textOn(c))),
                  ),
                )),
      ),
    );
  }
}
