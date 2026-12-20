import 'dart:math' as math;

import 'package:flexanatomy/app/theme/app_theme.dart';
import 'package:flexanatomy/core/errors.dart';
import 'package:flexanatomy/design/states.dart';
import 'package:flexanatomy/design/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppButton', () {
    testWidgets('renders label and fires callback', (tester) async {
      var tapped = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: AppButton(label: 'Start', onPressed: () => tapped = true),
        ),
      ));
      expect(find.text('Start'), findsOneWidget);
      await tester.tap(find.text('Start'));
      expect(tapped, isTrue);
    });

    testWidgets('shows spinner and blocks taps while loading', (tester) async {
      var tapped = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: AppButton(label: 'Save', loading: true, onPressed: () => tapped = true),
        ),
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(AppButton), warnIfMissed: false);
      expect(tapped, isFalse);
    });

    testWidgets('disabled when onPressed is null', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: Scaffold(body: AppButton(label: 'Off', onPressed: null)),
      ));
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull);
    });
  });

  group('AppTextField', () {
    testWidgets('shows inline error text', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: const Scaffold(
          body: AppTextField(label: 'Email', errorText: 'Enter a valid email'),
        ),
      ));
      expect(find.text('Enter a valid email'), findsOneWidget);
      expect(find.text('Email'), findsOneWidget);
    });
  });

  group('AppChip', () {
    testWidgets('reflects selected state and responds to tap', (tester) async {
      var selected = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AppChip(
              label: 'Chest',
              selected: selected,
              onTap: () => setState(() => selected = !selected),
            ),
          ),
        ),
      ));
      expect(
        tester.widget<FilterChip>(find.byType(FilterChip)).selected,
        isFalse,
      );
      await tester.tap(find.byType(FilterChip));
      await tester.pump();
      expect(
        tester.widget<FilterChip>(find.byType(FilterChip)).selected,
        isTrue,
      );
    });
  });

  group('EmptyState / ErrorState', () {
    testWidgets('EmptyState shows title, message and CTA', (tester) async {
      var pressed = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: EmptyState(
            title: 'No exercises match',
            message: 'Try again',
            actionLabel: 'Clear',
            onAction: () => pressed = true,
          ),
        ),
      ));
      expect(find.text('No exercises match'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Clear'), findsOneWidget);
      await tester.tap(find.text('Clear'));
      await tester.pump();
      expect(pressed, isTrue, reason: 'CTA must invoke onAction');
    });

    testWidgets('ErrorState retry invokes callback', (tester) async {
      var retried = false;
      await tester.pumpWidget(MaterialApp(
        theme: buildAppTheme(brightness: Brightness.dark),
        home: Scaffold(
          body: ErrorState(message: 'Boom', onRetry: () => retried = true),
        ),
      ));
      expect(find.text('Boom'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, isTrue);
    });

    testWidgets('SkeletonList renders placeholder items', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: SkeletonList(itemCount: 3)),
      ));
      expect(find.byType(Skeleton), findsNWidgets(3));
      await tester.pump(const Duration(seconds: 2)); // allow animation ticks
    });
  });

  group('AppBadge', () {
    testWidgets('renders label', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: AppBadge(label: 'PRO')),
      ));
      expect(find.text('PRO'), findsOneWidget);
    });
  });

  group('Design token contrast (WCAG AA)', () {
    double luminance(Color c) {
      double channel(double v) {
        final s = v / 255;
        return s <= 0.03928
            ? s / 12.92
            : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
      }
      return 0.2126 * channel(c.r * 255) +
          0.7152 * channel(c.g * 255) +
          0.0722 * channel(c.b * 255);
    }

    double ratio(Color fg, Color bg) {
      final l1 = luminance(fg);
      final l2 = luminance(bg);
      final hi = l1 > l2 ? l1 : l2;
      final lo = l1 > l2 ? l2 : l1;
      return (hi + 0.05) / (lo + 0.05);
    }

    test('dark theme body text ≥ 4.5:1 on bg and surface', () {
      expect(ratio(AppColors.textPrimary, AppColors.bg), greaterThanOrEqualTo(4.5));
      expect(ratio(AppColors.textPrimary, AppColors.surface), greaterThanOrEqualTo(4.5));
      expect(ratio(AppColors.textSecondary, AppColors.bg), greaterThanOrEqualTo(4.5));
      expect(ratio(AppColors.textSecondary, AppColors.surface), greaterThanOrEqualTo(4.5));
    });

    test('light theme body text ≥ 4.5:1', () {
      expect(
        ratio(AppColors.lightTextPrimary, AppColors.lightBg),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        ratio(AppColors.lightTextSecondary, AppColors.lightBg),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('primary on dark surfaces meets 3:1 for large text/UI', () {
      expect(ratio(AppColors.primary, AppColors.bg), greaterThanOrEqualTo(3.0));
      expect(ratio(AppColors.primary, AppColors.surface), greaterThanOrEqualTo(3.0));
    });
  });

  group('AppException mapping', () {
    test('mapException passes through AppException unchanged', () {
      const original = ValidationException('bad input');
      expect(mapException(original), same(original));
    });

    test('mapException wraps unknown errors as UnexpectedException', () {
      final mapped = mapException(StateError('db down'), context: 'loading');
      expect(mapped, isA<UnexpectedException>());
      expect(mapped.message, contains('loading'));
    });
  });
}
