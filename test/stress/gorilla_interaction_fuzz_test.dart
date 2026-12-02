import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/notification/notification.dart';
import 'package:flutter_test/flutter_test.dart';

/// High-intensity gorilla tests hammering single surfaces:
/// 1. Inline Reply/Snooze cross-fade + keyboard Escape/focus + context menu
/// 2. Ballistic swipe / snap-back / reorder / relocate pointer chaos
/// 3. Dual-scope mount/unmount & dispatch interleavings
void main() {
  group('UI Gorilla Pointer, Keyboard & Focus Fuzzing', () {
    for (final seed in const [314, 1337]) {
      testWidgets(
        'inline actions, keyboard shortcuts, and context menu gorilla '
        '(seed=$seed)',
        (final tester) async {
          await tester.binding.setSurfaceSize(const Size(1100, 820));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final controller = NotificationController(
            channels: {
              const NotificationChannel(
                name: 'gorilla',
                position: QueuePosition.topRight,
                defaultDismissDuration: Duration(seconds: 6),
              ),
            },
            queues: {
              const NotificationQueue(position: QueuePosition.topRight),
            },
          );
          addTearDown(controller.dispose);

          await tester.pumpWidget(
            MaterialApp(
              builder: (final context, final child) => NotificationScope(
                controller: controller,
                child: child!,
              ),
              home: const Scaffold(
                body: Center(child: Text('Gorilla Stage')),
              ),
            ),
          );
          await tester.pump();

          var buttonHits = 0;
          var replyHits = 0;
          var snoozeHits = 0;

          final cardActions = [
            Reply(
              dismissOnSubmit: false,
              onSubmitted: (final _) => replyHits++,
            ),
            Snooze.presets(
              const [
                Duration(milliseconds: 500),
                Duration(minutes: 15),
              ],
              onSnoozed: (final _) => snoozeHits++,
            ),
            const Pin(),
            Button(
              label: 'Ping',
              emphasis: NotificationActionEmphasis.primary,
              dismissOnPressed: false,
              onPressed: () => buttonHits++,
            ),
          ];

          controller.show(
            AppNotification(
              id: 'gorilla_card',
              title: 'Interactive Target',
              message: 'Hammer footer inline controls, focus, and menus',
              channelName: 'gorilla',
              actions: cardActions,
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 350));

          final rng = Random(seed);
          for (var step = 0; step < 85; step++) {
            // Re-spawn cleanly if card was snoozed or dismissed mid-fuzz
            if (find.byType(NotificationWidget).evaluate().isEmpty) {
              await tester.pump(const Duration(milliseconds: 600));
              if (find.byType(NotificationWidget).evaluate().isEmpty) {
                controller.show(
                  AppNotification(
                    id: 'gorilla_card',
                    title: 'Interactive Target',
                    message: 'Respawned @$step',
                    channelName: 'gorilla',
                    actions: cardActions,
                  ),
                );
                await tester.pump();
                await tester.pump(const Duration(milliseconds: 350));
              }
            }

            final cardFinder = find.byType(NotificationWidget);
            if (cardFinder.evaluate().isEmpty) {
              continue;
            }
            final state =
                tester.state<NotificationWidgetState>(cardFinder.first);
            final actionChoice = rng.nextInt(10);

            switch (actionChoice) {
              case 0:
              case 1:
                // Open Reply or submit/type text
                final replyBtn = find.text('Reply');
                if (replyBtn.evaluate().isNotEmpty) {
                  await tester.tap(replyBtn.last, warnIfMissed: false);
                } else {
                  final tf = find.byType(TextField);
                  if (tf.evaluate().isNotEmpty) {
                    await tester.enterText(
                      tf.first,
                      rng.nextBool() ? "Don't stop \$50!" : '   ',
                    );
                    if (rng.nextBool()) {
                      final sendBtn = find.byTooltip('Send');
                      if (sendBtn.evaluate().isNotEmpty) {
                        await tester.tap(sendBtn.first, warnIfMissed: false);
                      }
                    }
                  }
                }
              case 2:
              case 3:
                // Open Snooze preset picker or pick preset/cancel
                final snoozeBtn = find.text('Snooze');
                if (snoozeBtn.evaluate().isNotEmpty) {
                  await tester.tap(snoozeBtn.last, warnIfMissed: false);
                } else {
                  final preset15 = find.text('15m');
                  final presetFast = find.text('0s');
                  final cancelBtn = find.byTooltip('Cancel');
                  if (rng.nextInt(4) == 0 && presetFast.evaluate().isNotEmpty) {
                    await tester.tap(presetFast.first, warnIfMissed: false);
                  } else if (rng.nextBool() && preset15.evaluate().isNotEmpty) {
                    await tester.tap(preset15.first, warnIfMissed: false);
                  } else if (cancelBtn.evaluate().isNotEmpty) {
                    await tester.tap(cancelBtn.last, warnIfMissed: false);
                  }
                }
              case 4:
                // Toggle Pin / Ping footer buttons when resting
                final pinBtn = find.text('Pin');
                final unpinBtn = find.text('Unpin');
                final pingBtn = find.text('Ping');
                if (rng.nextBool() && pinBtn.evaluate().isNotEmpty) {
                  await tester.tap(pinBtn.last, warnIfMissed: false);
                } else if (rng.nextBool() && unpinBtn.evaluate().isNotEmpty) {
                  await tester.tap(unpinBtn.last, warnIfMissed: false);
                } else if (pingBtn.evaluate().isNotEmpty) {
                  await tester.tap(pingBtn.last, warnIfMissed: false);
                }
              case 5:
                // Escape / Alt+N / Tab / E / P keyboard fuzz
                final keyChoice = rng.nextInt(5);
                if (keyChoice == 0) {
                  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
                } else if (keyChoice == 1) {
                  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
                } else if (keyChoice == 2) {
                  await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
                } else if (keyChoice == 3) {
                  await tester.sendKeyEvent(LogicalKeyboardKey.keyP);
                } else {
                  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
                  await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
                  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
                }
              case 6:
                // Secondary click open / close context menu
                if (state.isContextMenuOpen) {
                  await tester.tap(
                    find.text('Gorilla Stage'),
                    warnIfMissed: false,
                  );
                } else {
                  await tester.tap(
                    cardFinder.first,
                    buttons: kSecondaryMouseButton,
                    warnIfMissed: false,
                  );
                }
              case 7:
                // Mutate notification body / reset timer mid-interaction
                controller.update(
                  'gorilla_card',
                  message: 'Live mutated payload @$step',
                  resetTimer: rng.nextBool(),
                );
              case 8:
                // Toggle queue stasis quickly
                if (rng.nextBool()) {
                  controller.pauseQueue(QueuePosition.topRight);
                } else {
                  controller.resumeQueue(QueuePosition.topRight);
                }
              case 9:
                // Rapidly cancel inline control if open via Escape
                await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            }

            // Use short fractional pumps to catch AnimatedSwitcher races
            await tester.pump(Duration(milliseconds: 30 + rng.nextInt(140)));

            expect(
              tester.takeException(),
              isNull,
              reason: 'Gorilla exception at seed=$seed, step=$step',
            );
          }

          // After AnimatedSwitcher settles and inline Escape runs, pauseReasons
          // must not retain stale TimerPauseReason.action tokens
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump(const Duration(milliseconds: 250));
          final remainingCards = find.byType(NotificationWidget);
          if (remainingCards.evaluate().isNotEmpty) {
            final settledState =
                tester.state<NotificationWidgetState>(remainingCards.first);
            expect(
              settledState.pauseReasons,
              isNot(contains(TimerPauseReason.action)),
              reason: 'Stale action pause reason after inline settle',
            );
          }

          expect(buttonHits + replyHits + snoozeHits, greaterThan(0));
          controller
            ..resumeAll()
            ..dismissAll(clearBacklog: true);
          await tester.pumpAndSettle(const Duration(seconds: 3));
          controller.dismissAll(clearBacklog: true);
          await tester.pumpAndSettle();
        },
      );
    }

    testWidgets(
      'drag, partial-swipe abort, ballistic dismiss & relocate gorilla',
      (final tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final controller = NotificationController(
          queues: {
            NotificationQueue(
              position: QueuePosition.topRight,
              maxStackSize: 4,
              dragBehavior: const Dismiss(
                egress: DismissEgress.horizontal(),
              ),
              longPressDragBehavior: ReorderAndRelocate.to(
                positions: const {QueuePosition.bottomRight},
              ),
            ),
          },
          channels: {
            const NotificationChannel(
              name: 'drag_test',
              position: QueuePosition.topRight,
              defaultDismissDuration: Duration(seconds: 10),
            ),
          },
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            builder: (final context, final child) => NotificationScope(
              controller: controller,
              child: child!,
            ),
            home: const Scaffold(body: SizedBox.expand()),
          ),
        );
        await tester.pump();

        final rng = Random(5150);
        for (var i = 0; i < 6; i++) {
          controller.show(
            AppNotification(
              id: 'drag_$i',
              title: 'Draggable #$i',
              message: 'Swipe or relocate me',
              channelName: 'drag_test',
            ),
          );
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));

        for (var step = 0; step < 30; step++) {
          final cards = find.byType(NotificationWidget);
          if (cards.evaluate().length < 2) {
            controller.show(
              AppNotification(
                id: 'drag_respawn_$step',
                title: 'Respawn #$step',
                message: 'Keep stack populated',
                channelName: 'drag_test',
              ),
            );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));
            continue;
          }

          final target = cards.at(rng.nextInt(cards.evaluate().length));
          final start = tester.getCenter(target);
          final mode = rng.nextInt(3);

          if (mode == 0) {
            // Partial horizontal drag (snap back)
            await tester.dragFrom(start, Offset(rng.nextBool() ? 35 : -35, 0));
          } else if (mode == 1) {
            // Strong horizontal fling toward egress
            await tester.fling(
              target,
              Offset(rng.nextBool() ? 420 : -420, 0),
              1200,
              warnIfMissed: false,
            );
          } else {
            // Mid-drag mutation while dragging horizontally
            final gesture = await tester.startGesture(start);
            await gesture.moveBy(const Offset(40, 8));
            await tester.pump(const Duration(milliseconds: 40));
            controller.update(
              controller.activeNotifications.first.id,
              message: 'Updated mid-drag $step',
            );
            await gesture.up();
          }

          await tester.pump(const Duration(milliseconds: 120));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Drag gorilla exception at step $step',
          );
        }

        controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle(const Duration(seconds: 2));
        expect(controller.activeNotifications, isEmpty);
      },
    );

    testWidgets(
      'dual-scope mount/unmount interleaving isolates controllers cleanly',
      (final tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ctrlA = NotificationController(
          queues: {const NotificationQueue(position: QueuePosition.topRight)},
        );
        final ctrlB = NotificationController(
          queues: {const NotificationQueue(position: QueuePosition.topRight)},
        );
        addTearDown(() {
          ctrlA.dispose();
          ctrlB.dispose();
        });

        var mountB = true;
        late StateSetter rebuildRoot;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (final context, final setState) {
                  rebuildRoot = setState;
                  return Row(
                    children: [
                      Expanded(
                        child: NotificationScope(
                          controller: ctrlA,
                          useRootOverlay: false,
                          child: const Center(child: Text('Tenant A')),
                        ),
                      ),
                      if (mountB)
                        Expanded(
                          child: NotificationScope(
                            controller: ctrlB,
                            useRootOverlay: false,
                            child: const Center(child: Text('Tenant B')),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pump();

        final rng = Random(8080);
        for (var i = 0; i < 40; i++) {
          if (i % 5 == 0) {
            rebuildRoot(() => mountB = !mountB);
            await tester.pump();
          }

          ctrlA.tryShow(
            AppNotification(
              id: 'a_$i',
              message: 'Scope A $i',
              dismissDuration: const Duration(milliseconds: 600),
            ),
          );
          // Even when unmounted, tryShow on B must be safe (returns null)
          ctrlB.tryShow(
            AppNotification(
              id: 'b_$i',
              message: 'Scope B $i',
              dismissDuration: const Duration(milliseconds: 600),
            ),
          );

          await tester.pump(Duration(milliseconds: 40 + rng.nextInt(90)));
          expect(tester.takeException(), isNull);
        }

        ctrlA.dismissAll(clearBacklog: true);
        ctrlB.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle(const Duration(seconds: 2));
        expect(ctrlA.activeNotifications, isEmpty);
        expect(ctrlB.activeNotifications, isEmpty);
      },
    );
  });
}
