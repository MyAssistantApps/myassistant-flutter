import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/apple_kit.dart';
import '../design/neon_tokens.dart';
import '../design/neon_widgets.dart';
import '../services/api_service.dart';
import '../services/app_feedback.dart';

/// STANDING RULES (2026-12-18): the user's permanent instructions, on a
/// page of their own. They were an inline editor halfway down the You tab;
/// now the tab shows one row ("3 rules") and this page holds the list,
/// examples to tap when it is empty, swipe-to-delete and the add field.
///
/// Same routes as before: GET/POST /profile/instructions and
/// DELETE /profile/instructions/:id. A failed save keeps the typed text;
/// a second tap mid-save is ignored.
class StandingRulesScreen extends StatefulWidget {
  const StandingRulesScreen({super.key});

  @override
  State<StandingRulesScreen> createState() => _StandingRulesScreenState();
}

class _StandingRulesScreenState extends State<StandingRulesScreen> {
  static const _examples = [
    'Always ask before sending messages',
    'Address me by my first name',
    'Keep answers short unless I ask for detail',
    'Never book anything without confirming the price',
  ];

  final _newRule = TextEditingController();
  final _focus = FocusNode();
  List<dynamic>? _rules;
  bool _failed = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _newRule.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _failed = false);
    final r = await ApiService.getJson('/profile/instructions');
    if (!mounted) return;
    setState(() {
      if (r == null) {
        // A failed fetch keeps the rules already on screen.
        _failed = _rules == null;
      } else {
        _rules = (r['instructions'] as List?) ?? [];
      }
    });
  }

  Future<void> _add([String? text]) async {
    final t = (text ?? _newRule.text).trim();
    if (t.isEmpty || _saving) return;
    setState(() => _saving = true);
    final r = await ApiService.sendJson('/profile/instructions',
        method: 'POST', body: {'instruction': t});
    if (!mounted) return;
    setState(() => _saving = false);
    if (r == null) {
      AppFeedback.show('Unable to save the rule. Please try again.',
          context: context, tone: FeedbackTone.error);
      return;
    }
    HapticFeedback.lightImpact();
    if (text == null) _newRule.clear();
    await _load();
  }

  Future<bool> _remove(Map r) async {
    final res = await ApiService.sendJson('/profile/instructions/${r['id']}',
        method: 'DELETE');
    if (!mounted) return false;
    if (res == null) {
      AppFeedback.show('Unable to remove the rule. Please try again.',
          context: context, tone: FeedbackTone.error);
      return false;
    }
    HapticFeedback.selectionClick();
    setState(() => _rules = [
          for (final x in _rules ?? const []) if (x['id'] != r['id']) x
        ]);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final rules = _rules;
    return NeonScaffold(
      appBar: appleAppBar(context, 'Standing Rules'),
      body: rules == null
          ? (_failed
              ? NeonErrorState(
                  message: 'Unable to Load Your Rules', onRetry: _load)
              : const NeonLoader.page(semanticLabel: 'Loading your rules'))
          : ListView(
              padding: EdgeInsets.fromLTRB(
                  16, 8, 16, 28 + MediaQuery.paddingOf(context).bottom),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
                  child: Text(
                    'Instructions your assistant follows every time. You can '
                    'also say them in conversation.',
                    style: TextStyle(
                        color: Neon.textLo,
                        fontSize: NeonType.footnote,
                        height: 1.4),
                  ),
                ),
                _AddField(
                  controller: _newRule,
                  focus: _focus,
                  saving: _saving,
                  onAdd: () => _add(),
                ),
                const SizedBox(height: 24),
                if (rules.isEmpty) ...[
                  const GroupLabel('Try One'),
                  GroupedCard(
                    dividerInset: 60,
                    children: [
                      for (final e in _examples)
                        AppleRow(
                          leading: IconTile(
                              Icons.lightbulb_rounded, AppleColors.purple,
                              size: 30),
                          title: e,
                          titleMaxLines: 2,
                          trailing: Icon(Icons.add_rounded,
                              color: Neon.violet, size: 22),
                          onTap: _saving ? null : () => _add(e),
                        ),
                    ],
                  ),
                ] else ...[
                  GroupLabel(rules.length == 1
                      ? '1 Rule'
                      : '${rules.length} Rules'),
                  GroupedCard(
                    dividerInset: 60,
                    children: [
                      for (final r in rules.whereType<Map>())
                        Dismissible(
                          key: ValueKey('rule-${r['id']}'),
                          direction: DismissDirection.endToStart,
                          confirmDismiss: (_) => _remove(r),
                          background: Container(
                            color: Neon.error,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: const Icon(Icons.delete_rounded,
                                color: Colors.white),
                          ),
                          child: AppleRow(
                            leading: IconTile(
                                Icons.rule_rounded, AppleColors.purple,
                                size: 30),
                            title: '${r['instruction'] ?? ''}',
                            titleMaxLines: 4,
                            trailing: IconButton(
                              tooltip: 'Remove Rule',
                              icon: Icon(Icons.close_rounded,
                                  size: 18, color: Neon.textDim),
                              onPressed: () => _remove(r),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text('Swipe left on a rule to remove it.',
                        style: TextStyle(
                            color: Neon.textLo, fontSize: NeonType.caption)),
                  ),
                ],
              ],
            ),
    );
  }
}

class _AddField extends StatelessWidget {
  const _AddField({
    required this.controller,
    required this.focus,
    required this.saving,
    required this.onAdd,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final bool saving;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      focusNode: focus,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      style: TextStyle(color: Neon.textHi),
      onSubmitted: (_) => onAdd(),
      decoration: InputDecoration(
        hintText: 'Add a rule, e.g. "Always…"',
        hintStyle: TextStyle(color: Neon.textDim),
        filled: true,
        fillColor: Neon.surface,
        prefixIcon: Icon(Icons.edit_note_rounded, color: Neon.textDim),
        suffixIcon: saving
            ? const Padding(
                padding: EdgeInsets.all(12),
                child: NeonLoader.inline(),
              )
            : IconButton(
                tooltip: 'Add Rule',
                onPressed: onAdd,
                icon: Icon(Icons.add_circle_rounded, color: Neon.violet),
              ),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Neon.rSm),
            borderSide: BorderSide(color: Neon.line)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(Neon.rSm),
            borderSide: BorderSide(color: Neon.line)),
      ),
    );
  }
}
