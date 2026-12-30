/// KI-Vorschlag „Plan anpassen“: Anfrage bauen und Antwort prüfen.
///
/// Reines Dart ohne Netz. Gesendet wird nur das Nötigste: Übungs-IDs und
/// -namen aus dem Katalog, Ziele des Plans und die letzten Leistungen –
/// keine Namen von Personen, keine Notizen. Die KI schlägt vor, der Nutzer
/// übernimmt (CLIENT-GUIDE § 8).
library;

/// Übung im Plan, wie sie an die KI geht.
class CoachExercise {
  const CoachExercise({
    required this.id,
    required this.name,
    required this.tracking,
    required this.sets,
    required this.repMin,
    required this.repMax,
    this.targetSeconds,
    required this.restSeconds,
    this.recent = const [],
  });

  final String id;
  final String name;

  /// `weight_reps` | `reps` | `duration` | `cardio`.
  final String tracking;
  final int sets;
  final int repMin;
  final int repMax;
  final int? targetSeconds;
  final int restSeconds;

  /// Letzte Trainings (neueste zuerst): je Training die Sätze.
  final List<CoachSession> recent;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'tracking': tracking,
    'sets': sets,
    'rep_min': repMin,
    'rep_max': repMax,
    if (targetSeconds != null) 'target_seconds': targetSeconds,
    'rest_seconds': restSeconds,
    'recent': [for (final r in recent) r.toJson()],
  };
}

class CoachSession {
  const CoachSession(this.daysAgo, this.sets);

  final int daysAgo;

  /// Je Satz: kg (oder null), Wiederholungen (oder null), Sekunden (oder null).
  final List<(double?, int?, int?)> sets;

  Map<String, Object?> toJson() => {
    'days_ago': daysAgo,
    'sets': [
      for (final (kg, reps, sec) in sets)
        {'kg': ?kg, 'reps': ?reps, 'seconds': ?sec},
    ],
  };
}

/// Vorschlag für eine Übung.
class CoachChange {
  const CoachChange({
    required this.id,
    required this.sets,
    required this.repMin,
    required this.repMax,
    this.targetSeconds,
    required this.restSeconds,
    this.reason = '',
  });

  final String id;
  final int sets;
  final int repMin;
  final int repMax;
  final int? targetSeconds;
  final int restSeconds;
  final String reason;
}

class CoachSuggestion {
  const CoachSuggestion(this.summary, this.changes);

  final String summary;
  final List<CoachChange> changes;
}

abstract final class PlanCoach {
  /// Systemanweisung (Sprache der Antwort = App-Sprache).
  static String system(String languageCode) =>
      'You are a careful strength and fitness coach. You get one training '
      'plan with recent results. Suggest small, safe adjustments to sets, '
      'rep ranges, hold/cardio time and rest so the person keeps progressing '
      'without overload. Keep exercises; only change targets. Prefer '
      'conservative changes, especially for children or beginners. '
      'Answer only with JSON matching the schema. Write "summary" and every '
      '"reason" in ${languageCode == 'de' ? 'German' : 'English'}, short and '
      'friendly.';

  static Map<String, Object?> input({
    required List<CoachExercise> exercises,
    required int weeklyGoal,
    String kind = 'adult',
    int? age,
  }) => {
    'person': {'kind': kind, 'age': ?age},
    'weekly_goal': weeklyGoal,
    'exercises': [for (final e in exercises) e.toJson()],
  };

  /// JSON-Schema der erwarteten Antwort (für `format`).
  static const Map<String, dynamic> schema = {
    'type': 'object',
    'properties': {
      'summary': {'type': 'string'},
      'changes': {
        'type': 'array',
        'items': {
          'type': 'object',
          'properties': {
            'id': {'type': 'string'},
            'sets': {'type': 'integer'},
            'rep_min': {'type': 'integer'},
            'rep_max': {'type': 'integer'},
            'target_seconds': {'type': 'integer'},
            'rest_seconds': {'type': 'integer'},
            'reason': {'type': 'string'},
          },
          'required': ['id', 'sets', 'rep_min', 'rep_max', 'rest_seconds'],
        },
      },
    },
    'required': ['summary', 'changes'],
  };

  /// Antwort prüfen: nur bekannte Übungen, Werte in sinnvollen Grenzen,
  /// nur echte Änderungen.
  static CoachSuggestion parse(
    Map<String, dynamic> json,
    List<CoachExercise> plan,
  ) {
    final byId = {for (final e in plan) e.id: e};
    final changes = <CoachChange>[];
    final seen = <String>{};
    final raw = json['changes'];
    for (final c in raw is List ? raw : const []) {
      if (c is! Map) continue;
      final id = c['id'];
      if (id is! String || !seen.add(id)) continue;
      final current = byId[id];
      if (current == null) continue;
      int? number(String k) => switch (c[k]) {
        final int v => v,
        final double v => v.round(),
        final String v => int.tryParse(v),
        _ => null,
      };
      final sets = (number('sets') ?? current.sets).clamp(1, 10);
      var repMin = (number('rep_min') ?? current.repMin).clamp(1, 50);
      var repMax = (number('rep_max') ?? current.repMax).clamp(1, 50);
      if (repMin > repMax) (repMin, repMax) = (repMax, repMin);
      final rest = (number('rest_seconds') ?? current.restSeconds).clamp(0, 600);
      final timed = current.tracking == 'duration' || current.tracking == 'cardio';
      final target = timed
          ? (number('target_seconds') ?? current.targetSeconds)?.clamp(5, 4 * 3600)
          : current.targetSeconds;
      final change = CoachChange(
        id: id,
        sets: sets,
        repMin: repMin,
        repMax: repMax,
        targetSeconds: target,
        restSeconds: rest,
        reason: (c['reason'] is String ? c['reason'] as String : '').trim(),
      );
      final same = change.sets == current.sets &&
          change.repMin == current.repMin &&
          change.repMax == current.repMax &&
          change.targetSeconds == current.targetSeconds &&
          change.restSeconds == current.restSeconds;
      if (!same) changes.add(change);
    }
    final summary = json['summary'];
    return CoachSuggestion(summary is String ? summary.trim() : '', changes);
  }
}
