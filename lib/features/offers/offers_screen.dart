import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../services/app_feedback.dart';
import 'offer_card.dart';
import 'gender_choice.dart';
import 'offers_service.dart';
import 'personal_opt_in.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  OFFERS FOR YOU (owner, 2026-12-07: "don't add unwanted things there.
///  Just personal things is enough").
///
///  Three things only: the offers picked for this person (one per thing
///  they want), the interests they were picked from (each removable), and
///  one switch, on by default. Interests are learned automatically from
///  what the user asks the assistant and adds to their shopping list.
/// ─────────────────────────────────────────────────────────────────────────
class OffersScreen extends StatefulWidget {
  const OffersScreen({super.key, this.service, this.onOpen});
  final OffersService? service;

  /// Test seam: open an offer's tracked link.
  final Future<bool> Function(PartnerOffer offer)? onOpen;

  @override
  State<OffersScreen> createState() => _OffersScreenState();
}

class _OffersScreenState extends State<OffersScreen> {
  OffersService get _service => widget.service ?? OffersService.instance;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await _service.load();
    if (mounted) setState(() => _failed = s == null && _service.current.value == null);
  }

  @override
  Widget build(BuildContext context) {
    return NeonScaffold(
      appBar: appleAppBar(context, 'Offers for You'),
      body: ValueListenableBuilder<OffersSummary?>(
        valueListenable: _service.current,
        builder: (context, s, _) {
          if (s == null) {
            return _failed
                ? NeonErrorState(
                    message: 'Unable to Load Offers',
                    onRetry: () {
                      setState(() => _failed = false);
                      _load();
                    })
                : const Center(child: NeonLoader.inline(size: 28, semanticLabel: 'Loading'));
          }
          return RefreshIndicator(onRefresh: _load, child: _body(s));
        },
      ),
    );
  }

  Widget _body(OffersSummary s) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          // OFF UNTIL TURNED ON (2026-12-08): the picks for the profile's
          // gender are shown either way; this card says what turning it on
          // means, in the server's own words, and turns it on.
          // WHO ARE YOU SHOPPING FOR? (2026-12-08: an account with no gender
          // saw neutral picks and nothing that asked.) First on the page,
          // as a question with a button, not as one more picture card.
          if (s.offers.any((o) => o.asksForGender)) _genderCard(),
          if (!s.personal) _turnOnCard(s),
          if (s.offers.where((o) => !o.isQuestion).isEmpty && s.personal)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: NeonEmptyState(
                icon: Icons.local_offer_rounded,
                title: 'Your Offers Will Appear Here',
                body: 'Tell the assistant what you want to buy, such as "I need running shoes", '
                    'and offers for it appear here and on Home.',
              ),
            )
          else
            // The server's own "turn on" card belongs to Home; here the
            // card above does that, with the notice beside it.
            for (final o in s.offers.where((o) => !o.isQuestion))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: OfferCard(offer: o, onOpen: widget.onOpen),
              ),
          if (s.personal && s.interests.isNotEmpty) ...[
            const GroupLabel('Your Interests'),
            Wrap(spacing: 8, runSpacing: 8, children: [for (final i in s.interests) _interestChip(i)]),
            const SizedBox(height: 8),
            Text('Learned from what you ask the assistant and add to your shopping list. '
                'Remove one and it is not learned again.',
                style: TextStyle(color: Neon.textLo, fontSize: NeonType.caption, height: 1.4)),
          ],
          const SizedBox(height: 24),
          GroupedCard(children: [
            AppleRow(
              title: 'Personalised Offers',
              subtitle: s.personal ? 'On' : 'Off',
              trailing: Switch(value: s.personal, onChanged: _saving ? null : (v) => _setPersonal(s, v)),
            ),
          ]),
          const SizedBox(height: 10),
          Text('Partner Offers may earn us a commission at no extra cost to you. '
              'Photos show the kind of item, not a particular product.',
              style: TextStyle(color: Neon.textDim, fontSize: NeonType.caption, height: 1.45)),
        ],
      );

  Widget _genderCard() => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Neon.surfaceHigh,
            borderRadius: BorderRadius.circular(Neon.rTile),
            border: Border.all(color: Neon.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.wc_rounded, size: 20, color: Neon.violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Set Who You Shop For',
                      style: NeonType.manrope(16, FontWeight.w800).copyWith(color: Neon.textHi)),
                ),
              ]),
              const SizedBox(height: 8),
              Text('Choose Male or Female and the picks will suit you. You can change it at any time under You, then Shopping.',
                  style: TextStyle(color: Neon.textLo, fontSize: NeonType.caption, height: 1.45)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: () => GenderChoice.pick(context, offers: _service),
                  child: const Text('Choose'),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _turnOnCard(OffersSummary s) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Neon.surfaceHigh,
            borderRadius: BorderRadius.circular(Neon.rTile),
            border: Border.all(color: Neon.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.auto_awesome_rounded, size: 20, color: Neon.violet),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Offers Chosen for You',
                      style: NeonType.manrope(16, FontWeight.w800).copyWith(color: Neon.textHi)),
                ),
              ]),
              const SizedBox(height: 8),
              Text(PersonalOptIn.noticeOf(s),
                  style: TextStyle(color: Neon.textLo, fontSize: NeonType.caption, height: 1.45)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: _saving ? null : () => _setPersonal(s, true),
                  child: const Text('Turn On Personalised Offers'),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _interestChip(OfferInterest i) => InputChip(
        avatar: Icon(OfferCard.iconOf(i.topic), size: 16, color: Neon.violet),
        label: Text(i.label),
        labelStyle: NeonType.manrope(13, FontWeight.w600).copyWith(color: Neon.textHi),
        backgroundColor: Neon.surfaceHigh,
        side: BorderSide(color: Neon.line),
        shape: const StadiumBorder(),
        deleteIcon: Icon(Icons.close_rounded, size: 16, color: Neon.textLo),
        deleteButtonTooltipMessage: 'Remove ${i.label}',
        onDeleted: () => _remove(i),
      );

  Future<void> _remove(OfferInterest i) async {
    HapticFeedback.selectionClick();
    final ok = await _service.removeInterest(i.id);
    if (!mounted) return;
    AppFeedback.show(ok ? 'Removed ${i.label}.' : 'Unable to remove ${i.label}. Please try again.',
        context: context, tone: ok ? FeedbackTone.success : FeedbackTone.error);
  }

  /// Turning off says what goes first; turning on needs no questions.
  Future<void> _setPersonal(OffersSummary s, bool on) async {
    HapticFeedback.selectionClick();
    if (!on) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Turn Off Personalised Offers?'),
          content: const Text('Your interests will be deleted and nothing new will be learned.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Turn Off')),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    setState(() => _saving = true);
    final err = await _service.setPersonal(on, noticeVersion: s.noticeVersion);
    if (!mounted) return;
    setState(() => _saving = false);
    if (err != null) AppFeedback.show(err, context: context, tone: FeedbackTone.error);
  }
}
