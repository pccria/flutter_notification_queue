import 'package:flutter/material.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/notification/interaction/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DismissEgress', () {
    const cardSize = Size(300, 80);

    group('DismissEgressHorizontal', () {
      const egress = DismissEgressHorizontal();

      test('allows horizontal swipes and rejects vertical vectors', () {
        expect(
          egress.allowsVector(const Offset(-100, 0), QueuePosition.topCenter),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(100, 0), QueuePosition.topCenter),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(0, -100), QueuePosition.topCenter),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(0, 100), QueuePosition.topCenter),
          isFalse,
        );
      });

      test('respects allowLeft and allowRight flags', () {
        const leftOnly = DismissEgressHorizontal(allowRight: false);
        expect(
          leftOnly.allowsVector(const Offset(-50, 0), QueuePosition.centerLeft),
          isTrue,
        );
        expect(
          leftOnly.allowsVector(const Offset(50, 0), QueuePosition.centerLeft),
          isFalse,
        );

        const rightOnly = DismissEgressHorizontal(allowLeft: false);
        expect(
          rightOnly.allowsVector(
            const Offset(-50, 0),
            QueuePosition.centerLeft,
          ),
          isFalse,
        );
        expect(
          rightOnly.allowsVector(const Offset(50, 0), QueuePosition.centerLeft),
          isTrue,
        );
      });
    });

    group('DismissEgressOutward', () {
      const egress = DismissEgressOutward();

      test('allows upward/downward egress for topCenter and bottomCenter', () {
        // topCenter: up only
        expect(
          egress.allowsVector(const Offset(0, -50), QueuePosition.topCenter),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(0, 50), QueuePosition.topCenter),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(-50, 0), QueuePosition.topCenter),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(50, 0), QueuePosition.topCenter),
          isFalse,
        );

        // bottomCenter: down only
        expect(
          egress.allowsVector(const Offset(0, 50), QueuePosition.bottomCenter),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(0, -50), QueuePosition.bottomCenter),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(-50, 0), QueuePosition.bottomCenter),
          isFalse,
        );
      });

      test('allows outward horizontal egress for centerLeft and centerRight',
          () {
        expect(
          egress.allowsVector(const Offset(-50, 0), QueuePosition.centerLeft),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(50, 0), QueuePosition.centerLeft),
          isFalse,
        );

        expect(
          egress.allowsVector(const Offset(50, 0), QueuePosition.centerRight),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(-50, 0), QueuePosition.centerRight),
          isFalse,
        );
      });

      test(
          'allows exiting toward either adjacent bezel on corners and rejects '
          'inward diagonals', () {
        // topLeft allows up, left, and up-left diagonal, blocks right/down/inward
        expect(
          egress.allowsVector(const Offset(0, -50), QueuePosition.topLeft),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(-50, 0), QueuePosition.topLeft),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(-50, -50), QueuePosition.topLeft),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(50, 0), QueuePosition.topLeft),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(0, 50), QueuePosition.topLeft),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(-50, 40), QueuePosition.topLeft),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(40, -50), QueuePosition.topLeft),
          isFalse,
        );

        // bottomRight allows down or right, blocks up or left
        expect(
          egress.allowsVector(const Offset(0, 50), QueuePosition.bottomRight),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(50, 0), QueuePosition.bottomRight),
          isTrue,
        );
        expect(
          egress.allowsVector(const Offset(-50, 0), QueuePosition.bottomRight),
          isFalse,
        );
        expect(
          egress.allowsVector(const Offset(0, -50), QueuePosition.bottomRight),
          isFalse,
        );
      });

      test('enforces minimum vertical target floor of 120px before scaling',
          () {
        // 40% of max(80, 120) = 48px
        expect(
          egress.calculateProgress(
            offset: const Offset(0, -24),
            cardSize: cardSize,
            position: QueuePosition.topCenter,
          ),
          closeTo(0.5, 0.01),
        );
        expect(
          egress.isCommit(
            offset: const Offset(0, -34),
            velocity: Velocity.zero,
            cardSize: cardSize,
            position: QueuePosition.topCenter,
          ),
          isFalse,
        );
        expect(
          egress.isCommit(
            offset: const Offset(0, -49),
            velocity: Velocity.zero,
            cardSize: cardSize,
            position: QueuePosition.topCenter,
          ),
          isTrue,
        );
      });
    });

    group('DismissEgressAny', () {
      const egress = DismissEgressAny();

      test('permits egress in any direction with non-zero distance', () {
        expect(
          egress.allowsVector(const Offset(10, 10), QueuePosition.topCenter),
          isTrue,
        );
        expect(
          egress.allowsVector(
            const Offset(-10, -10),
            QueuePosition.bottomRight,
          ),
          isTrue,
        );
        expect(
          egress.allowsVector(Offset.zero, QueuePosition.topCenter),
          isFalse,
        );
      });

      test('progress is continuous across the 45-degree diagonal', () {
        final belowDiag = egress.calculateProgress(
          offset: const Offset(34, 33),
          cardSize: cardSize,
          position: QueuePosition.topRight,
        );
        final aboveDiag = egress.calculateProgress(
          offset: const Offset(33, 34),
          cardSize: cardSize,
          position: QueuePosition.topRight,
        );
        expect((aboveDiag - belowDiag).abs(), lessThan(0.05));
      });
    });

    group('isCommit Evaluation', () {
      const egress = DismissEgressHorizontal();

      test('commits when relative distance exceeds 40% of card width', () {
        // 40% of 300px = 120px
        expect(
          egress.isCommit(
            offset: const Offset(125, 0),
            velocity: Velocity.zero,
            cardSize: cardSize,
            position: QueuePosition.topRight,
          ),
          isTrue,
        );

        // 35% of 300px = 105px (insufficient)
        expect(
          egress.isCommit(
            offset: const Offset(105, 0),
            velocity: Velocity.zero,
            cardSize: cardSize,
            position: QueuePosition.topRight,
          ),
          isFalse,
        );
      });

      test('commits on velocity fling even with negligible displacement', () {
        // Only 15px displacement, but 800px/s velocity
        expect(
          egress.isCommit(
            offset: const Offset(15, 0),
            velocity: const Velocity(pixelsPerSecond: Offset(800, 0)),
            cardSize: cardSize,
            position: QueuePosition.topRight,
            escapeVelocity: 600.0,
          ),
          isTrue,
        );

        // High velocity in disallowed direction is rejected
        expect(
          egress.isCommit(
            offset: const Offset(0, 15),
            velocity: const Velocity(pixelsPerSecond: Offset(0, 800)),
            cardSize: cardSize,
            position: QueuePosition.topRight,
            escapeVelocity: 600.0,
          ),
          isFalse,
        );
      });
    });

    group('Progress Calculation', () {
      const egress = DismissEgressHorizontal();

      test('calculates normalized progress along allowed vector', () {
        // Target is 300 * 0.40 = 120px
        expect(
          egress.calculateProgress(
            offset: const Offset(60, 0),
            cardSize: cardSize,
            position: QueuePosition.topRight,
          ),
          closeTo(0.5, 0.01),
        );

        expect(
          egress.calculateProgress(
            offset: const Offset(120, 0),
            cardSize: cardSize,
            position: QueuePosition.topRight,
          ),
          closeTo(1.0, 0.01),
        );

        // Disallowed direction yields 0.0 progress
        expect(
          egress.calculateProgress(
            offset: const Offset(0, 100),
            cardSize: cardSize,
            position: QueuePosition.topRight,
          ),
          0.0,
        );
      });
    });

    group('Viscous Damping & Rubber-Banding', () {
      test('dampAxis provides soft asymptotic bounds', () {
        expect(DismissEgress.dampAxis(0), 0.0);
        expect(DismissEgress.dampAxis(10), greaterThan(0.0));
        expect(DismissEgress.dampAxis(100), lessThanOrEqualTo(32.0));
        expect(DismissEgress.dampAxis(-100), greaterThanOrEqualTo(-32.0));
      });

      test('applyViscousDamping preserves allowed axis and damps forbidden',
          () {
        const egress = DismissEgressHorizontal();
        final result = egress.applyViscousDamping(
          const Offset(100, 50),
          QueuePosition.topCenter,
        );
        // Horizontal is 1:1
        expect(result.dx, 100.0);
        // Vertical is rubber-band damped
        expect(result.dy, lessThan(32.0));
        expect(result.dy, greaterThan(0.0));
      });
    });

    group('effectiveEgress resolution', () {
      test('resolves effectiveEgress from configured egress', () {
        const defaultDismiss = Dismiss();
        expect(defaultDismiss.effectiveEgress, isA<DismissEgressHorizontal>());

        const modernDismiss = Dismiss(egress: DismissEgressOutward());
        expect(modernDismiss.effectiveEgress, isA<DismissEgressOutward>());
      });
    });

    group('EgressFlightOverlay trajectory', () {
      testWidgets(
        'zero-velocity slow left threshold drag flies LEFT, not right',
        (final tester) async {
          var completed = false;
          await tester.pumpWidget(
            MaterialApp(
              home: Stack(
                children: [
                  EgressFlightOverlay(
                    startOffset: const Offset(200, 100),
                    velocity: Velocity.zero,
                    relativeDisplacement: const Offset(-160, 0),
                    cardSize: cardSize,
                    position: QueuePosition.topCenter,
                    behavior: const Dismiss(),
                    onComplete: () => completed = true,
                    child: const SizedBox(
                      width: 300,
                      height: 80,
                      child: Text('FLIGHT_LEFT'),
                    ),
                  ),
                ],
              ),
            ),
          );

          await tester.pump(const Duration(milliseconds: 80));
          final midPos = tester.getTopLeft(find.text('FLIGHT_LEFT'));
          expect(midPos.dx, lessThan(200));

          await tester.pumpAndSettle();
          expect(completed, isTrue);
        },
      );

      testWidgets(
        'zero-velocity slow upward outward drag on topCenter flies UP',
        (final tester) async {
          var completed = false;
          await tester.pumpWidget(
            MaterialApp(
              home: Stack(
                children: [
                  EgressFlightOverlay(
                    startOffset: const Offset(200, 100),
                    velocity: Velocity.zero,
                    relativeDisplacement: const Offset(0, -60),
                    cardSize: cardSize,
                    position: QueuePosition.topCenter,
                    behavior: const Dismiss(egress: DismissEgress.outward()),
                    onComplete: () => completed = true,
                    child: const SizedBox(
                      width: 300,
                      height: 80,
                      child: Text('FLIGHT_UP'),
                    ),
                  ),
                ],
              ),
            ),
          );

          await tester.pump(const Duration(milliseconds: 80));
          final midPos = tester.getTopLeft(find.text('FLIGHT_UP'));
          expect(midPos.dy, lessThan(100));

          await tester.pumpAndSettle();
          expect(completed, isTrue);
        },
      );
    });
  });
}
