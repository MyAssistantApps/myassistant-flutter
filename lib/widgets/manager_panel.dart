import 'package:flutter/material.dart';

import '../design/neon_tokens.dart';
import '../features/assistant/state/assistant_engine.dart';

/// THE MANAGER PANEL (owner, 2026-12-02): shown at the top of the voice
/// screen while the Manager is answering in his own voice, so the change
/// of speaker is seen as well as heard. It goes when he has finished and
/// the assistant is back.
class ManagerPanel extends StatelessWidget {
  const ManagerPanel({super.key, required this.engine, required this.otherwise});

  final AssistantEngine engine;

  /// What stands here when the Manager is not speaking.
  final Widget otherwise;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: engine.managerOn,
      builder: (context, on, _) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutBack,
        child: on ? const ManagerBadge(key: ValueKey('manager')) : otherwise,
      ),
    );
  }
}

class ManagerBadge extends StatelessWidget {
  const ManagerBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final gold = Neon.warning;
    return Semantics(
      liveRegion: true,
      label: 'The Manager is speaking',
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        decoration: BoxDecoration(
          color: gold.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(Neon.rLg),
          border: Border.all(color: gold.withValues(alpha: 0.6)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: gold,
                boxShadow: [
                  BoxShadow(color: gold.withValues(alpha: 0.45), blurRadius: 12),
                ],
              ),
              child: Icon(Icons.workspace_premium_rounded,
                  size: 20, color: Neon.surface),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Manager',
                      style: TextStyle(
                          color: Neon.textHi,
                          fontSize: NeonType.callout,
                          fontWeight: FontWeight.w700)),
                  Text('Answering You in Person',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Neon.textLo, fontSize: NeonType.caption)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
