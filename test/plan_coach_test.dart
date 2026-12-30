import 'package:flutter_test/flutter_test.dart';
import 'package:mai_fitness/domain/plan_coach.dart';

void main() {
  const plan = [
    CoachExercise(id: 'squat', name: 'Kniebeuge', tracking: 'weight_reps', sets: 3, repMin: 8, repMax: 12, restSeconds: 90),
    CoachExercise(id: 'plank', name: 'Unterarmstütz', tracking: 'duration', sets: 3, repMin: 8, repMax: 12, targetSeconds: 30, restSeconds: 60),
  ];

  test('Antwort wird geprüft: nur bekannte Übungen, Grenzen, echte Änderungen', () {
    final s = PlanCoach.parse({
      'summary': ' Gut dabei! ',
      'changes': [
        {'id': 'squat', 'sets': 40, 'rep_min': 12, 'rep_max': 6, 'rest_seconds': 120, 'reason': 'Mehr Pause'},
        {'id': 'squat', 'sets': 1, 'rep_min': 1, 'rep_max': 1, 'rest_seconds': 0},
        {'id': 'deadlift', 'sets': 3, 'rep_min': 5, 'rep_max': 5, 'rest_seconds': 180},
        {'id': 'plank', 'sets': 3, 'rep_min': 8, 'rep_max': 12, 'rest_seconds': 60, 'target_seconds': '30'},
        'kaputt',
      ],
    }, plan);
    expect(s.summary, 'Gut dabei!');
    expect(s.changes, hasLength(1));
    final c = s.changes.single;
    expect(c.id, 'squat');
    expect(c.sets, 10);
    expect((c.repMin, c.repMax), (6, 12));
    expect(c.restSeconds, 120);
    expect(c.reason, 'Mehr Pause');
  });

  test('Anfrage enthält keine Namen von Personen, nur Kennzahlen', () {
    final input = PlanCoach.input(exercises: plan, weeklyGoal: 3, kind: 'child', age: 12);
    expect(input['person'], {'kind': 'child', 'age': 12});
    expect((input['exercises'] as List).first, containsPair('id', 'squat'));
    expect(PlanCoach.system('de'), contains('German'));
  });

  test('kaputte Antwort ergibt keinen Vorschlag', () {
    expect(PlanCoach.parse({'changes': 'nein'}, plan).changes, isEmpty);
    expect(PlanCoach.parse({}, plan).summary, '');
  });
}
