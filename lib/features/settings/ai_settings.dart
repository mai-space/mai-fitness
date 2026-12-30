import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../data/settings.dart';
import '../../l10n/l10n.dart';

/// Vor dem ersten Einschalten erklären, wohin die Daten gehen (CLIENT-GUIDE
/// § 8). Liefert `true`, wenn die KI eingeschaltet ist.
Future<bool> ensureAiConsent(BuildContext context) async {
  final s = context.services;
  if (await s.settings.flag(SettingKeys.aiEnabled)) return true;
  if (!context.mounted) return false;
  final l10n = context.l10n;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      icon: const Icon(Icons.auto_awesome_outlined),
      title: Text(l10n.aiNoticeTitle),
      content: Text(l10n.aiNoticeText),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(l10n.aiNoticeOk)),
      ],
    ),
  );
  if (ok != true) return false;
  await s.settings.setFlag(SettingKeys.aiEnabled, true);
  return true;
}

/// Schalter „KI über den Familienserver“ (Standard aus).
class AiSwitchTile extends StatelessWidget {
  const AiSwitchTile({super.key, required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final s = context.services;
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: s.hub,
      builder: (context, _) => SwitchListTile(
        secondary: const Icon(Icons.auto_awesome_outlined),
        title: Text(l10n.aiSwitch),
        subtitle: Text(s.hub.connected ? l10n.aiSwitchText : l10n.aiNeedsHub),
        value: enabled && s.hub.connected,
        onChanged: !s.hub.connected
            ? null
            : (v) async {
                if (v) {
                  await ensureAiConsent(context);
                } else {
                  await s.settings.setFlag(SettingKeys.aiEnabled, false);
                }
              },
      ),
    );
  }
}
