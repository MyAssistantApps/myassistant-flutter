import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/neon_tokens.dart';
import 'offer_card.dart';
import 'offers_screen.dart';
import 'offers_service.dart';

/// FOR YOU, A HOME SECTION (owner, 2026-12-07: "put it in the home page,
/// a sliding window, how we have for buses, cars and hotels").
///
/// Sits on Home like Quick Tools, with the same heading, the same slide
/// every 4 s, and the same stop the moment a finger touches it. Each card
/// is a full photo. From the first open it shows fashion picked for the
/// user (the server's fashion-first picks); what they ask the assistant
/// for then takes the front of the row.
class ForYouSection extends StatefulWidget {
  const ForYouSection({super.key, this.service, this.interval = const Duration(seconds: 4), this.onOpen, this.onSeeAll});
  final OffersService? service;
  final Duration interval;

  /// Test seam for opening an offer.
  final Future<bool> Function(PartnerOffer offer)? onOpen;

  /// Opens a page the way Home opens every page.
  final void Function(Widget page)? onSeeAll;

  @override
  State<ForYouSection> createState() => _ForYouSectionState();
}

class _ForYouSectionState extends State<ForYouSection> {
  static const double _height = 210;
  OffersService get _service => widget.service ?? OffersService.instance;
  final _pages = PageController(viewportFraction: 0.9);
  Timer? _timer;
  int _at = 0;
  bool _held = false;

  @override
  void initState() {
    super.initState();
    _service.ensureFresh();
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  /// The user took over: the slide stops for good, as on Quick Tools.
  void _stopAuto() {
    _held = true;
    _timer?.cancel();
  }

  void _advance() {
    final n = _service.current.value?.offers.length ?? 0;
    if (!mounted || _held || n < 2 || !_pages.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) return;
    _pages.animateToPage((_at + 1) % n, duration: const Duration(milliseconds: 650), curve: Curves.easeInOutCubic);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _seeAll() {
    HapticFeedback.selectionClick();
    final page = OffersScreen(service: widget.service, onOpen: widget.onOpen);
    if (widget.onSeeAll != null) return widget.onSeeAll!(page);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<OffersSummary?>(
      valueListenable: _service.current,
      builder: (context, s, _) {
        final offers = s?.offers ?? const <PartnerOffer>[];
        if (offers.isEmpty) return const SizedBox.shrink();
        if (_at >= offers.length) _at = 0;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            header: true,
            child: Padding(
              padding: const EdgeInsets.only(left: Neon.s1, bottom: 10),
              child: Row(children: [
                Expanded(
                  child: Text('For You',
                      style: NeonType.manrope(21, FontWeight.w800).copyWith(color: Neon.textHi, letterSpacing: -0.6)),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _seeAll,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    child: Text('See All', style: NeonType.manrope(14, FontWeight.w700).copyWith(color: Neon.violet)),
                  ),
                ),
              ]),
            ),
          ),
          Listener(
            onPointerDown: (_) => _stopAuto(),
            child: SizedBox(
              height: _height,
              child: OverflowBox(
                maxWidth: MediaQuery.sizeOf(context).width,
                child: PageView.builder(
                  controller: _pages,
                  itemCount: offers.length,
                  onPageChanged: (i) => setState(() => _at = i),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: OfferCard(offer: offers[i], onOpen: widget.onOpen, aspectRatio: 1.6),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < offers.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _at ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: i == _at ? Neon.violet : Neon.textDim.withValues(alpha: 0.45),
                ),
              ),
          ]),
        ]);
      },
    );
  }
}
