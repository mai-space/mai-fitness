import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/services.dart';
import '../../data/repositories/exercise_repository.dart';
import '../../data/repositories/routine_repository.dart';
import '../../data/settings.dart';
import '../../domain/exercises/exercise.dart';
import '../../domain/plan_coach.dart';
import '../../l10n/l10n.dart';
import '../../widgets/common.dart';
import '../settings/ai_settings.dart';

/// Übung im Editor, wie der Coach sie braucht.
typedef CoachItem = ({Exercise exercise, PlanEntry entry});

/// Ist „Plan mit KI anpassen“ sichtbar? (verbunden + Schalter an)
Stream<bool> watchCoachEnabled(AppServices s) => s.settings
    .watch(SettingKeys.aiEnabled)
    .map((v) => v == '1' && s.hub.connected);

/// Vorschlag holen, zeigen und – nach Bestätigung – die neuen Ziele
/// zurückgeben (nur geänderte Übungen, Schlüssel = Übungs-ID).
Future<Map<String, CoachChange>?> runPlanCoach(
  BuildContext context,
  List<CoachItem> items,
) async {
  final s = context.services;
  final l10n = context.l10n;
  if (!await ensureAiConsent(context) || !context.mounted) return null;

  final cancelled = Completer<void>();
  final dialog = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (d) => AlertDialog(
      content: Row(
        children: [
          const CircularProgressIndicator(),
          const SizedBox(width: 16),
          Expanded(child: Text(l10n.aiThinking)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (!cancelled.isCompleted) cancelled.complete();
            Navigator.pop(d);
          },
          child: Text(l10n.commonCancel),
        ),
      ],
    ),
  );

  CoachSuggestion? result;
  String? error;
  try {
    final plan = await _plan(s, items);
    final request = () async {
      if (!await s.hub.aiAvailable()) throw const _Unavailable();
      final profile = await s.profiles.active();
      final age = profile?.birthYear == null ? null : DateTime.now().year - profile!.birthYear!;
      final json = await s.hub.aiJson(
        system: PlanCoach.system(l10n.localeName),
        input: PlanCoach.input(
          exercises: plan,
          weeklyGoal: await s.progress.weeklyGoal(),
          kind: profile?.kind ?? 'adult',
          age: age,
        ),
        schema: PlanCoach.schema,
      );
      return PlanCoach.parse(json, plan);
    }();
    result = await Future.any([request, cancelled.future.then((_) => null)]);
  } on _Unavailable {
    error = l10n.aiUnavailable;
  } catch (_) {
    error = l10n.aiFailed;
  }
  if (cancelled.isCompleted || !context.mounted) return null;
  Navigator.of(context, rootNavigator: true).pop();
  await dialog;
  if (!context.mounted) return null;
  if (error != null || result == null) {
    showSnack(context, error ?? l10n.aiFailed);
    return null;
  }
  if (result.changes.isEmpty) {
    showSnack(context, result.summary.isEmpty ? l10n.aiNoChanges : result.summary);
    return null;
  }
  final names = {for (final i in items) i.exercise.id: i.exercise.name};
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      icon: const Icon(Icons.auto_awesome_outlined),
      title: Text(l10n.aiSuggestionTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (result!.summary.isNotEmpty) Text(result.summary),
            for (final c in result.changes) ...[
              const SizedBox(height: 12),
              Text(names[c.id] ?? c.id, style: Theme.of(d).textTheme.titleSmall),
              Text('${l10n.aiSetsReps(c.sets, c.repMin, c.repMax)} · ${l10n.aiRest(c.restSeconds)}'),
              if (c.reason.isNotEmpty)
                Text(c.reason, style: Theme.of(d).textTheme.bodySmall),
            ],
            const SizedBox(height: 12),
            Text(l10n.aiHint, style: Theme.of(d).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: Text(l10n.commonCancel)),
        FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(l10n.aiApply)),
      ],
    ),
  );
  if (ok != true) return null;
  return {for (final c in result.changes) c.id: c};
}

class _Unavailable implements Exception {
  const _Unavailable();
}

Future<List<CoachExercise>> _plan(AppServices s, List<CoachItem> items) async {
  final now = DateTime.now();
  return [
    for (final i in items)
      CoachExercise(
        id: i.exercise.id,
        name: i.exercise.name,
        tracking: switch (i.exercise.tracking) {
          Tracking.weightReps => 'weight_reps',
          Tracking.reps => 'reps',
          Tracking.duration => 'duration',
          Tracking.cardio => 'cardio',
        },
        sets: i.entry.sets,
        repMin: i.entry.repMin,
        repMax: i.entry.repMax,
        targetSeconds: i.entry.targetSeconds,
        restSeconds: i.entry.restSeconds,
        recent: [
          for (final h in await s.workouts.history(i.exercise.id, limit: 3))
            CoachSession(now.difference(h.at).inDays, [
              for (final r in h.sets) (r.weightKg, r.reps, r.seconds),
            ]),
        ],
      ),
  ];
}
