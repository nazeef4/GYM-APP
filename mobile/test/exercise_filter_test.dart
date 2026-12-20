import 'package:flexanatomy/data/dto/exercise_models.dart';
import 'package:flexanatomy/data/repositories/content_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExerciseFilterNotifier', () {
    late ProviderContainer container;

    setUp(() => container = ProviderContainer());
    tearDown(() => container.dispose());

    // NB: local getters are not legal Dart inside a closure — use functions.
    ExerciseFilterNotifier notifier() =>
        container.read(exerciseFilterProvider.notifier);
    ExerciseFilter filter() => container.read(exerciseFilterProvider);

    test('initial state is default', () {
      expect(filter().muscleSlugs, isEmpty);
      expect(filter().sort, ExerciseSort.popularity);
      expect(filter().page, 0);
      expect(filter().search, isNull);
    });

    test('toggleMuscle adds then removes and resets paging', () {
      notifier().nextPage();
      notifier().nextPage();
      expect(filter().page, 2);

      notifier().toggleMuscle('biceps-brachii');
      expect(filter().muscleSlugs, ['biceps-brachii']);
      expect(filter().page, 0, reason: 'filter changes reset pagination');

      notifier().toggleMuscle('biceps-brachii');
      expect(filter().muscleSlugs, isEmpty);
    });

    test('multiple muscle filters accumulate', () {
      notifier().toggleMuscle('quadriceps');
      notifier().toggleMuscle('hamstrings');
      expect(filter().muscleSlugs, ['quadriceps', 'hamstrings']);
    });

    test('difficulty and equipment toggles are independent', () {
      notifier().toggleDifficulty('beginner');
      notifier().toggleEquipment('dumbbells');
      expect(filter().difficulties, ['beginner']);
      expect(filter().equipmentSlugs, ['dumbbells']);
      notifier().toggleDifficulty('beginner');
      expect(filter().difficulties, isEmpty);
      expect(filter().equipmentSlugs, ['dumbbells']);
    });

    test('sort changes do not clear selected filters', () {
      notifier().toggleMuscle('chest' /* any */.replaceAll('chest', 'pectoralis-major'));
      notifier().setSort(ExerciseSort.nameAsc);
      expect(filter().sort, ExerciseSort.nameAsc);
      expect(filter().muscleSlugs, hasLength(1));
    });

    test('setSearch replaces the query and resets page', () {
      notifier().nextPage();
      notifier().setSearch('bench');
      expect(filter().search, 'bench');
      expect(filter().page, 0);
      notifier().setSearch(null);
      expect(filter().search, isNull);
    });

    test('clear resets everything', () {
      notifier().toggleMuscle('lats');
      notifier().toggleDifficulty('advanced');
      notifier().setSearch('row');
      notifier().clear();
      expect(filter().muscleSlugs, isEmpty);
      expect(filter().difficulties, isEmpty);
      expect(filter().search, isNull);
      expect(filter().sort, ExerciseSort.popularity);
    });

    test('onlyAvailableEquipment toggles', () {
      notifier().setOnlyAvailable(true);
      expect(filter().onlyAvailableEquipment, isTrue);
      notifier().setOnlyAvailable(false);
      expect(filter().onlyAvailableEquipment, isFalse);
    });

    test('copyWith preserves unspecified fields', () {
      notifier().toggleMuscle('trapezius');
      final next = filter().copyWith(page: 3);
      expect(next.muscleSlugs, ['trapezius']);
      expect(next.page, 3);
      expect(next.search, isNull);
    });
  });

  group('ExerciseFilter equality (provider churn)', () {
    test('identical filters are equal → no rebuild', () {
      const a = ExerciseFilter(muscleSlugs: ['x'], page: 2);
      const b = ExerciseFilter(muscleSlugs: ['x'], page: 2);
      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      const c = ExerciseFilter(muscleSlugs: ['y'], page: 2);
      expect(a == c, isFalse);
    });
  });
}
