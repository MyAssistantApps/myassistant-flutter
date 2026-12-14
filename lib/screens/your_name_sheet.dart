import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/apple_kit.dart';
import '../design/neon_tokens.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';

/// YOUR NAME (2026-12-14). The user's own name, the one the assistant
/// calls them by and that people see in chats, changed in Settings →
/// Account (PUT /profile/details, which already takes `name`). Pops with
/// the saved name.
class YourNameSheet extends StatefulWidget {
  const YourNameSheet({super.key, this.initial = '', this.save});
  final String initial;

  /// Test seam: sends the name; null means it could not be saved.
  final Future<Map<String, dynamic>?> Function(String name)? save;

  @override
  State<YourNameSheet> createState() => _YourNameSheetState();

  @visibleForTesting
  static String? problemWithForTest(String raw) => _YourNameSheetState.problemWith(raw);
}

class _YourNameSheetState extends State<YourNameSheet> {
  late final _name = TextEditingController(text: widget.initial);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// What is wrong with the name as typed, or null.
  static String? problemWith(String raw) {
    final n = raw.trim();
    if (n.isEmpty) return null;
    if (n.length < 2) return 'Please enter at least 2 characters.';
    if (RegExp(r'[0-9@#$%^&*()_+=<>{}\[\]\\/|~`]').hasMatch(n)) {
      return 'Please use letters only.';
    }
    return null;
  }

  Future<void> _save() async {
    final n = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (n.isEmpty || problemWith(n) != null) return;
    if (n == widget.initial.trim()) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final send = widget.save ?? (v) => ApiService.sendJson('/profile/details', method: 'PUT', body: {'name': v});
    final r = await send(n);
    if (!mounted) return;
    if (r == null || r['rejected'] == true) {
      setState(() {
        _busy = false;
        _error = 'Unable to save your name. Check your connection and try again.';
      });
      return;
    }
    AuthService.instance.applyName(n);
    HapticFeedback.lightImpact();
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    final problem = problemWith(_name.text);
    final n = _name.text.trim();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your Name', style: NeonType.manrope(19, FontWeight.w800).copyWith(color: Neon.textHi)),
            const SizedBox(height: 6),
            Text('Your assistant calls you by this name, and people you chat with see it.',
                style: NeonType.manrope(14, FontWeight.w500).copyWith(color: Neon.textLo, height: 1.4)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => _save(),
              style: NeonType.manrope(17, FontWeight.w700).copyWith(color: Neon.textHi),
              decoration: InputDecoration(
                hintText: 'Your full name',
                counterText: '',
                filled: true,
                fillColor: Neon.surfaceHigh,
                errorText: problem ?? _error,
                errorMaxLines: 3,
                prefixIcon: Icon(Icons.person_outline_rounded, color: Neon.violet, size: 20),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 16),
            ApplePrimaryButton(
              label: _busy ? 'Saving…' : 'Save Name',
              icon: Icons.check_rounded,
              onPressed: n.isEmpty || problem != null || _busy ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
