import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/neon_tokens.dart';
import 'offer_card.dart';
import 'offers_screen.dart';
import 'offers_service.dart';

/// FOR YOU, ON HOME (owner, 2026-12-07: "a card kind of thing which keeps
/// on sliding, and shows the user's liking or current interest items").
///
/// One card per thing the user wants, newest first, sliding on its own
/// every few seconds and paused while a finger is on it. Nothing at all is
/// shown until the server knows something about the user, or when they
/// turned Personalised Offers off.
class ForYouCarousel extends StatefulWidget {
  const ForYouCarousel({super.key, this.service, this.interval = const Duration(seconds: 4), this.onOpen});
  final OffersService? service;
  final Duration interval;

  /// Test seam for opening an offer.
  final Future<bool> Function(PartnerOffer offer)? onOpen;

  @override
  State<ForYouCarousel> createState() => _ForYouCarouselState();
}

class _ForYouCarouselState extends State<ForYouCarousel> {
  /// Tall enough for the photo to read as the card (the bus cards' look).
  static const double _height = 220;
  OffersService get _service => widget.service ?? OffersService.instance;
  final _pages = PageController(viewportFraction: 0.9);
  Timer? _timer;
  int _page = 0;
  bool _touching = false;

  @override
  void initState() {
    super.initState();
    _service.ensureFresh();
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  void _advance() {
    final n = _service.current.value?.offers.length ?? 0;
    if (_touching || n < 2 || !_pages.hasClients) return;
    final next = (_page + 1) % n;
    if (next == 0) {
      _pages.jumpToPage(0);
    } else {
      _pages.animateToPage(next, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<OffersSummary?>(
      valueListenable: _service.current,
      builder: (context, s, _) {
        final offers = s == null || !s.personal ? const <PartnerOffer>[] : s.offers;
        if (offers.isEmpty) return const SizedBox.shrink();
        if (_page >= offers.length) _page = 0;
        return Padding(
          padding: const EdgeInsets.only(top: Neon.s5),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('For You',
                    style: NeonType.manrope(NeonType.headline, FontWeight.w800).copyWith(color: Neon.textHi)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => OffersScreen(service: widget.service))),
                child: const Text('See All'),
              ),
            ]),
            const SizedBox(height: Neon.s2),
            Listener(
              onPointerDown: (_) => _touching = true,
              onPointerUp: (_) => _touching = false,
              onPointerCancel: (_) => _touching = false,
              child: SizedBox(
                height: _height,
                // The cards run edge to edge past the page's 20 dp gutter,
                // so the next one peeks in from the right.
                child: OverflowBox(
                  maxWidth: MediaQuery.sizeOf(context).width,
                  child: PageView.builder(
                    controller: _pages,
                    padEnds: false,
                    itemCount: offers.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) => Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 20 : 6, right: 6),
                      child: OfferCard(offer: offers[i], onOpen: widget.onOpen, aspectRatio: 1.45),
                    ),
                  ),
                ),
              ),
            ),
            if (offers.length > 1) ...[
              const SizedBox(height: Neon.s3),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < offers.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _page ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _page ? Neon.violet : Neon.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
              ]),
            ],
          ]),
        );
      },
    );
  }
}
