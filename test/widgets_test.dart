import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:candela_front/app/checkin_screen.dart';
import 'package:candela_front/app/feed_screen.dart';
import 'package:candela_front/app/plans_screen.dart';
import 'package:candela_front/app/widgets.dart';
import 'package:candela_front/auth/widgets.dart';
import 'package:candela_front/models.dart';
import 'package:candela_front/services/auth_service.dart';
import 'package:candela_front/theme.dart';

void main() {
  testWidgets('CandelaLoader renders a neutral spinner', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CandelaLoader())),
    );

    final indicator = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(indicator.color, CandelaPalette.day.t2);
    expect(indicator.strokeWidth, 2);
  });

  testWidgets('CandelaLoader honours a custom size', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: CandelaLoader(size: 20))),
    );

    final sizedBox = tester.widget<SizedBox>(
      find
          .ancestor(
            of: find.byType(CircularProgressIndicator),
            matching: find.byType(SizedBox),
          )
          .first,
    );
    expect(sizedBox.width, 20);
    expect(sizedBox.height, 20);
  });

  group('Check-in TimerPill countdown', () {
    testWidgets('renders remaining seconds with mecha', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: TimerPill(secondsRemaining: 90)),
        ),
      );

      expect(find.text('90 s'), findsOneWidget);
      final mecha = tester.widget<Mecha>(find.byType(Mecha));
      expect(mecha.color, Colors.white);
    });

    testWidgets('renders urgent color state when <= 15 seconds remain', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: TimerPill(secondsRemaining: 10)),
        ),
      );

      expect(find.text('10 s'), findsOneWidget);
      final mecha = tester.widget<Mecha>(find.byType(Mecha));
      expect(mecha.color, CandelaPalette.night.red);
    });
  });

  group('FeedPhoto expired placeholder', () {
    testWidgets('renders expired photo placeholder when photoUrl is null', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: FeedPhoto(photoUrl: null))),
      );

      expect(find.text('Foto expirada'), findsOneWidget);
      expect(find.byIcon(Icons.hide_image_outlined), findsOneWidget);
    });
  });

  group('PlanStatusPill in Spanish', () {
    testWidgets('displays correct Spanish labels for all PlanStatus values', (
      tester,
    ) async {
      const expectations = {
        PlanStatus.pending: 'Esperando respuesta',
        PlanStatus.accepted: 'Aceptado',
        PlanStatus.completed: 'Concretado',
        PlanStatus.failed: 'No concretado',
        PlanStatus.declined: 'Declinado',
      };

      for (final entry in expectations.entries) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: PlanStatusPill(status: entry.key)),
          ),
        );

        expect(find.text(entry.value), findsOneWidget);
      }
    });
  });

  group('18+ age gate (isAdult)', () {
    test('turns 18 today is allowed', () {
      final today = DateTime(2026, 12, 10);
      expect(isAdult(DateTime(2008, 12, 10), now: today), isTrue);
    });

    test('turns 18 tomorrow is rejected', () {
      final today = DateTime(2026, 12, 10);
      expect(isAdult(DateTime(2008, 12, 11), now: today), isFalse);
    });

    test('born on Feb 29 turns 18 on March 1 in a non-leap year', () {
      final birth = DateTime(2008, 2, 29);
      expect(isAdult(birth, now: DateTime(2026, 2, 28)), isFalse);
      expect(isAdult(birth, now: DateTime(2026, 3, 1)), isTrue);
    });
  });

  group('AsyncView over AsyncValue', () {
    testWidgets('preserves previous data when a refresh fails', (tester) async {
      var attempt = 0;
      final provider = FutureProvider.autoDispose<String>((ref) async {
        attempt++;
        if (attempt == 1) return 'datos iniciales';
        throw const ApiException(message: 'sin red', statusCode: 0);
      });

      late WidgetRef capturedRef;
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  capturedRef = ref;
                  return AsyncView<String>(
                    value: ref.watch(provider),
                    builder: Text.new,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('datos iniciales'), findsOneWidget);

      capturedRef.invalidate(provider);
      await tester.pumpAndSettle();
      expect(find.text('datos iniciales'), findsOneWidget);
      expect(find.text('sin red'), findsNothing);
    });

    testWidgets('retrying after an error shows loading state', (tester) async {
      var attempt = 0;
      final secondAttempt = Completer<String>();
      final provider = FutureProvider.autoDispose<String>((ref) {
        attempt++;
        if (attempt == 1) {
          return Future<String>.error(
            const ApiException(message: 'fallo temporal', statusCode: 500),
          );
        }
        return secondAttempt.future;
      });

      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => AsyncView<String>(
                  value: ref.watch(provider),
                  onRetry: () => ref.invalidate(provider),
                  builder: Text.new,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('fallo temporal'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(find.byType(CandelaLoader), findsOneWidget);
      expect(find.text('fallo temporal'), findsNothing);

      secondAttempt.complete('recuperado');
      await tester.pumpAndSettle();
      expect(find.text('recuperado'), findsOneWidget);
    });
  });
}
