import 'package:flexanatomy/data/dto/exercise_models.dart';
import 'package:flexanatomy/data/dto/user_models.dart';
import 'package:flexanatomy/data/dto/workout_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Exercise JSON', () {
    const embedded = {
      'id': 'e1',
      'slug': 'bench-press',
      'name': 'Bench Press',
      'description': 'Press the bar.',
      'difficulty': 'intermediate',
      'category': 'strength',
      'is_premium': false,
      'content_version': '1.0.0',
      'popularity_score': 98.5,
      'recommended_sets': 4,
      'recommended_reps': 8,
      'rest_seconds': 120,
      'thumbnail_url': 'https://cdn.example/t.webp',
      'exercise_muscles': [
        {
          'role': 'primary',
          'side': 'both',
          'muscles': {'id': 'm1', 'slug': 'pectoralis-major', 'name': 'Pectoralis major'},
        },
        {
          'role': 'secondary',
          'side': 'both',
          'muscles': {'id': 'm2', 'slug': 'triceps-brachii', 'name': 'Triceps brachii'},
        },
      ],
      'exercise_equipment': [
        {
          'equipment': {'id': 'q1', 'slug': 'barbell', 'name': 'Barbell', 'category': 'barbells'},
        },
      ],
      'exercise_tutorials': [
        {
          'title': 'Technique',
          'starting_position': 'Flat on bench',
          'breathing': 'Inhale down',
          'common_mistakes': ['Bouncing'],
          'safety_notes': 'Use a spotter',
          'exercise_steps': [
            {'step_number': 1, 'instruction': 'Unrack'},
            {'step_number': 2, 'instruction': 'Lower'},
          ],
        },
      ],
    };

    test('parses embedded relations into the domain model', () {
      final ex = Exercise.fromJson(embedded);
      expect(ex.id, 'e1');
      expect(ex.primaryMuscles.single.slug, 'pectoralis-major');
      expect(ex.secondaryMuscles.single.slug, 'triceps-brachii');
      expect(ex.equipment.single.category, 'barbells');
      expect(ex.steps, hasLength(2));
      expect(ex.tutorial!.commonMistakes, ['Bouncing']);
      expect(ex.popularityScore, 98.5);
      expect(ex.targetsPrimary, isTrue);
    });

    test('is premium gated correctly', () {
      final ex = Exercise.fromJson({...embedded, 'is_premium': true});
      expect(ex.isPremium, isTrue);
    });

    test('muscle RPC row adapter maps role without nested muscle', () {
      final ex = Exercise.fromMuscleRpcRow({
        'exercise_id': 'e9',
        'slug': 'push-up',
        'name': 'Push-Up',
        'description': 'd',
        'difficulty': 'beginner',
        'category': 'strength',
        'role': 'secondary',
        'is_premium': false,
      });
      expect(ex.id, 'e9');
      expect(ex.targetsPrimary, isFalse); // role was secondary
      expect(ex.primaryMuscles, isEmpty);
    });

    test('copyWith preserves identity fields', () {
      final ex = Exercise.fromJson(embedded);
      final copy = ex.copyWith(steps: const []);
      expect(copy.id, ex.id);
      expect(copy.steps, isEmpty);
      expect(copy.tutorial, isNotNull);
    });
  });

  group('SetEntry volume formula', () {
    test('volume = reps × weight, warm-ups excluded', () {
      const working = SetEntry(setNumber: 1, reps: 8, weightKg: 60);
      const warmup = SetEntry(setNumber: 1, reps: 10, weightKg: 20, isWarmup: true);
      expect(working.volume, 480);
      expect(warmup.volume, 0);
      expect(VolumeCalculator.total(const [working, working, working]), 1440);
    });

    test('bodyweight sets (0 kg) contribute zero tonnage', () {
      const bw = SetEntry(setNumber: 1, reps: 20, weightKg: 0);
      expect(bw.volume, 0);
    });

    test('sessionTotal sums across exercises', () {
      const se1 = SessionExercise(
        id: 's1',
        exerciseId: 'e1',
        exerciseSlug: 'a',
        exerciseName: 'A',
        sortOrder: 0,
        sets: [SetEntry(setNumber: 1, reps: 10, weightKg: 50)],
      );
      const se2 = SessionExercise(
        id: 's2',
        exerciseId: 'e2',
        exerciseSlug: 'b',
        exerciseName: 'B',
        sortOrder: 1,
        sets: [SetEntry(setNumber: 1, reps: 5, weightKg: 100)],
      );
      expect(VolumeCalculator.sessionTotal(const [se1, se2]), 1000);
    });
  });

  group('SetEntry JSON', () {
    test('round-trips with id and client uuid', () {
      const entry = SetEntry(
        id: 'set-1',
        setNumber: 2,
        reps: 12,
        weightKg: 42.5,
        clientUuid: 'cu-1',
      );
      final json = entry.toJson();
      final back = SetEntry.fromJson(json);
      expect(back.id, 'set-1');
      expect(back.setNumber, 2);
      expect(back.reps, 12);
      expect(back.weightKg, 42.5);
      expect(back.clientUuid, 'cu-1');
    });
  });

  group('WorkoutSession', () {
    test('withUpdatedSets only touches the target exercise', () {
      const s1 = SessionExercise(
          id: 'x', exerciseId: 'e', exerciseSlug: 's', exerciseName: 'S', sortOrder: 0);
      const s2 = SessionExercise(
          id: 'y', exerciseId: 'e2', exerciseSlug: 's2', exerciseName: 'S2', sortOrder: 1);
      final session = WorkoutSession(
        id: 'sess',
        title: 'Push',
        status: 'active',
        startedAt: DateTime(2026, 12, 19, 9),
        exercises: const [s1, s2],
      );
      final updated = session.withUpdatedSets(
        'x',
        const [SetEntry(setNumber: 1, reps: 5, weightKg: 100)],
      );
      expect(updated.exercises.first.sets, hasLength(1));
      expect(updated.exercises.last.sets, isEmpty);
      expect(updated.exercises.first.exerciseName, 'S');
    });
  });

  group('Profile', () {
    test('onboarding completeness requires experience + location', () {
      const p = Profile(id: '1', displayName: 'A', email: 'a@b.c');
      expect(p.onboardingComplete, isFalse);
      final done = p.copyWith(experienceLevel: 'beginner', trainingLocation: 'gym');
      expect(done.onboardingComplete, isTrue);
    });

    test('toJson omits null sensitive fields safely', () {
      const p = Profile(id: '1', displayName: 'A', email: 'a@b.c');
      final json = p.toJson();
      expect(json.containsKey('date_of_birth'), isTrue); // key present, null value
      expect(json['date_of_birth'], isNull);
      expect(json['experience_level'], isNull);
    });
  });

  group('SubscriptionStatus', () {
    test('isPremium requires active, unexpired entitlement', () {
      final active = SubscriptionStatus(
        entitlements: const [
          Entitlement(entitlement: 'premium', active: true),
        ],
        fetchedAt: DateTime.now(),
      );
      expect(active.isPremium, isTrue);

      final expired = SubscriptionStatus(
        entitlements: [
          Entitlement(
            entitlement: 'premium',
            active: true,
            validUntil: DateTime.now().subtract(const Duration(days: 1)),
          ),
        ],
        fetchedAt: DateTime.now(),
      );
      expect(expired.isPremium, isFalse);

      final inactive = SubscriptionStatus(
        entitlements: const [
          Entitlement(entitlement: 'premium', active: false),
        ],
        fetchedAt: DateTime.now(),
      );
      expect(inactive.isPremium, isFalse);
    });

    test('entitlement cache goes stale after 24h (offline trust limit)', () {
      final fresh = SubscriptionStatus(
        entitlements: const [],
        fetchedAt: DateTime.now().subtract(const Duration(hours: 23)),
      );
      final stale = SubscriptionStatus(
        entitlements: const [],
        fetchedAt: DateTime.now().subtract(const Duration(hours: 25)),
      );
      expect(fresh.isStale, isFalse);
      expect(stale.isStale, isTrue);
      expect(SubscriptionStatus.cacheTtl, const Duration(hours: 24));
    });
  });

  group('DashboardSummary', () {
    test('parses aggregate payload', () {
      final s = DashboardSummary.fromJson({
        'total_workouts': 12,
        'weekly_workouts': 3,
        'current_streak': 5,
        'total_volume_kg': 15400.5,
        'weekly_minutes': 180,
        'muscles_trained_this_week': ['quadriceps', 'pectoralis-major'],
        'recent_workouts': [
          {'title': 'Push', 'total_volume_kg': 3200},
        ],
        'personal_records': [
          {'exercise': 'bench', 'reps': 8, 'weight_kg': 100},
        ],
        'goal_types': ['strength'],
        'last_workout_at': '2026-12-18T10:00:00Z',
      });
      expect(s.totalWorkouts, 12);
      expect(s.currentStreak, 5);
      expect(s.musclesTrainedThisWeek, hasLength(2));
      expect(s.recentWorkouts, hasLength(1));
      expect(s.lastWorkoutAt, isNotNull);
    });
  });
}
