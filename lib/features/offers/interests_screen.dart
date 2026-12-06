import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/apple_kit.dart';
import '../../design/neon_tokens.dart';
import '../../design/neon_widgets.dart';
import '../../services/app_feedback.dart';
import 'offers_service.dart';

/// ─────────────────────────────────────────────────────────────────────────
///  WHAT WE KNOW ABOUT YOU (owner, 2026-12-06): everything used to pick
///  offers, where it came from, and a way to delete each item or all of
///  them. Interests can be added only while Personalised Offers is on.
/// ─────────────────────────────────────────────────────────────────────────
class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key, this.service, required this.personalOn, required this.topics});
  final OffersService? service;
  final bool personalOn;
  final List<(String, String)> topics;

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  OffersService get _service => widget.service ?? OffersService.instance;
  List<OfferInterest>? _items;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await _service.interests();
    if (!mounted) return;
    setState(() {
      _failed = items == null && _items == null;
      if (items != null) _items = items;
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return NeonScaffold(
      appBar: appleAppBar(context, 'What We Know About You'),
      body: items == null
          ? (_failed
              ? NeonErrorState(
                  message: 'Unable to Load Your Data',
                  onRetry: () {
                    setState(() => _failed = false);
                    _load();
                  })
              : const Center(child: NeonLoader.inline(size: 28, semanticLabel: 'Loading')))
          : RefreshIndicator(onRefresh: _load, child: _body(items)),
    );
  }

  Widget _body(List<OfferInterest> items) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(
              widget.personalOn
                  ? 'This is everything we use to pick offers for you. It stays on our servers and is never given to stores or advertisers.'
                  : 'Personalised Offers is off, so nothing about you is used for offers. Turn it on in Offers & Savings to add interests.',
              style: TextStyle(color: Neon.textLo, fontSize: 13, height: 1.45)),
          const GroupLabel('Your Interests'),
          GroupedCard(children: [
            if (items.isEmpty)
              const AppleRow(title: 'No Interests Saved', subtitle: 'Nothing is stored for offers.'),
            for (final i in items)
              AppleRow(
                title: i.label,
                subtitle: i.byAssistant ? 'Saved by the assistant when you asked' : 'Added by you',
                trailing: IconButton(
                  tooltip: 'Delete',
                  icon: Icon(Icons.delete_outline_rounded, color: Neon.textLo),
                  onPressed: () => _remove(i),
                ),
              ),
            if (widget.personalOn)
              AppleRow(
                leading: Icon(Icons.add_rounded, color: Neon.violet),
                title: 'Add an Interest',
                titleColor: Neon.violet,
                onTap: _add,
              ),
          ]),
          if (widget.personalOn) ...[
            const GroupLabel('Also Used'),
            const GroupedCard(children: [
              AppleRow(
                title: 'Birthdays and Anniversaries',
                titleMaxLines: 2,
                subtitle: 'Of the people you asked the assistant to remember, to suggest a gift a few days before. '
                    'Patients and clients are never used. Ask the assistant to forget a date to remove it.',
              ),
            ]),
          ],
          if (items.isNotEmpty) ...[
            const SizedBox(height: 18),
            Center(
              child: TextButton(onPressed: _clear, child: const Text('Delete All Interests')),
            ),
          ],
        ],
      );

  Future<void> _remove(OfferInterest i) async {
    HapticFeedback.selectionClick();
    final ok = await _service.removeInterest(i.id);
    if (!mounted) return;
    if (ok) {
      setState(() => _items = [...?_items]..removeWhere((x) => x.id == i.id));
    } else {
      AppFeedback.show('Unable to delete that interest. Please try again.', context: context, tone: FeedbackTone.error);
    }
  }

  Future<void> _clear() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete All Interests?'),
        content: const Text('Every interest saved for offers will be deleted. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Delete All')),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await _service.clearInterests();
    if (!mounted) return;
    if (ok) {
      setState(() => _items = const []);
      AppFeedback.show('All interests were deleted.', context: context, tone: FeedbackTone.success);
    } else {
      AppFeedback.show('Unable to delete your interests. Please try again.', context: context, tone: FeedbackTone.error);
    }
  }

  Future<void> _add() async {
    if (widget.topics.isEmpty) return;
    var topic = widget.topics.first.$1;
    final detail = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Add an Interest'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: topic,
              isExpanded: true,
              items: [for (final t in widget.topics) DropdownMenuItem(value: t.$1, child: Text(t.$2))],
              onChanged: (v) => set(() => topic = v ?? topic),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: detail,
              maxLength: 80,
              decoration: const InputDecoration(hintText: 'Optional, for example running shoes'),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    final err = await _service.addInterest(topic, detail.text);
    if (!mounted) return;
    if (err != null) {
      AppFeedback.show(err, context: context, tone: FeedbackTone.error);
      return;
    }
    await _load();
  }
}
