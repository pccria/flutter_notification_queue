import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_test/flutter_test.dart';

/// Deterministic model-based monkey harness exercising notification queue
/// lifecycle transitions, priority preemption, stasis, snooze, pin, update,
/// relocate, reorder, and viewport resizing with per-step invariant checks.
void main() {
  group('Seeded Smart-Monkey State Machine & Invariants', () {
    const seeds = [101, 2026, 4242, 99991];

    for (final seed in seeds) {
      testWidgets(
        'random operation sequence preserves invariants (seed=$seed)',
        (final tester) async {
          await _runSeededMonkeySession(tester, seed: seed, steps: 120);
        },
      );
    }

    testWidgets(
      'high-pressure reconfigure + burst storm leaves clean state',
      (final tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final controller = NotificationController(
          maxHistoryEntries: 200,
          queues: {
            const NotificationQueue(
              position: QueuePosition.topRight,
              maxStackSize: 2,
            ),
            const NotificationQueue(
              position: QueuePosition.bottomRight,
              maxStackSize: 3,
              groupingBehavior: QueueGroupingBehavior(
                enabled: true,
                maxBeforeGrouping: 2,
              ),
            ),
          },
          channels: {
            ...NotificationChannel.standardChannels(),
            const NotificationChannel(
              name: 'ops',
              position: QueuePosition.topRight,
              defaultDismissDuration: Duration(seconds: 2),
              defaultActions: [
                Pin(),
                Snooze.presets([
                  Duration(seconds: 2),
                  Duration(minutes: 5),
                ]),
              ],
            ),
          },
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(_buildHarness(controller));
        await tester.pump();

        final rng = Random(777);
        final trace = <String>[];

        for (var i = 0; i < 80; i++) {
          final id = 'storm_${i % 24}';
          if (i % 15 == 10) {
            final newMax = 1 + rng.nextInt(3);
            trace.add('step $i: reconfigure(topRight maxStackSize=$newMax)');
            controller.reconfigure(
              queues: {
                NotificationQueue(
                  position: QueuePosition.topRight,
                  maxStackSize: newMax,
                ),
                const NotificationQueue(
                  position: QueuePosition.bottomRight,
                  maxStackSize: 3,
                  groupingBehavior: QueueGroupingBehavior(
                    enabled: true,
                    maxBeforeGrouping: 2,
                  ),
                ),
              },
            );
          }

          final op = rng.nextInt(5);
          switch (op) {
            case 0:
            case 1:
              trace.add('step $i: show($id)');
              controller.show(
                AppNotification(
                  id: id,
                  title: 'Alert $i',
                  message: 'Burst payload #$i for $id',
                  channelName: rng.nextBool() ? 'ops' : 'info',
                  groupKey: rng.nextBool() ? 'grp_${i % 3}' : null,
                  priority: NotificationPriority
                      .values[rng.nextInt(NotificationPriority.values.length)],
                  actions: rng.nextBool() ? null : const [],
                ),
              );
            case 2:
              trace.add('step $i: update($id)');
              controller.update(
                id,
                message: 'Mutated payload #$i',
                resetTimer: rng.nextBool(),
              );
            case 3:
              trace.add('step $i: snooze/pin($id)');
              if (rng.nextBool()) {
                controller.pinById(id);
              } else {
                controller.snoozeById(id, const Duration(seconds: 1));
              }
            case 4:
              trace.add('step $i: dismissGroup');
              controller.dismissGroup('grp_${rng.nextInt(3)}');
          }

          await tester.pump(Duration(milliseconds: 25 + rng.nextInt(150)));
          _assertMonkeyInvariants(
            tester,
            controller,
            seed: 777,
            step: i,
            trace: trace,
          );
        }

        // Let snoozed/dismiss timers flush completely and assert clean teardown
        controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle(const Duration(seconds: 5));
        controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle();

        expect(controller.activeNotifications, isEmpty);
        expect(controller.pendingNotifications, isEmpty);
      },
    );
  });
}

Widget _buildHarness(final NotificationController controller) => MaterialApp(
      builder: (final context, final child) => NotificationScope(
        controller: controller,
        child: child!,
      ),
      home: const Scaffold(
        body: Center(child: Text('Monkey Harness')),
      ),
    );

Future<void> _runSeededMonkeySession(
  final WidgetTester tester, {
  required final int seed,
  required final int steps,
}) async {
  await tester.binding.setSurfaceSize(const Size(1200, 860));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  final rng = Random(seed);
  final controller = NotificationController(
    maxHistoryEntries: 250,
    queues: {
      NotificationQueue(
        position: QueuePosition.topRight,
        maxStackSize: 3,
        dragBehavior: Relocate.to(
          const {QueuePosition.bottomRight},
        ),
      ),
      const NotificationQueue(
        position: QueuePosition.topLeft,
        maxStackSize: 2,
        groupingBehavior: QueueGroupingBehavior(
          enabled: true,
          maxBeforeGrouping: 2,
        ),
      ),
    },
    channels: {
      ...NotificationChannel.standardChannels(
        position: QueuePosition.topRight,
        defaultDismissDuration: const Duration(seconds: 3),
      ),
      const NotificationChannel(
        name: 'reminders',
        position: QueuePosition.bottomRight,
        defaultDismissDuration: Duration(seconds: 4),
        defaultActions: [
          Pin(),
          Snooze.presets([
            Duration(seconds: 1),
            Duration(minutes: 5),
          ]),
        ],
      ),
      const NotificationChannel(
        name: 'chat',
        position: QueuePosition.topLeft,
        defaultDismissDuration: Duration(seconds: 5),
      ),
    },
  );
  addTearDown(controller.dispose);

  final events = <NotificationEvent>[];
  final sub = controller.events.listen(events.add);
  addTearDown(sub.cancel);

  await tester.pumpWidget(_buildHarness(controller));
  await tester.pump();

  final channels = ['info', 'success', 'warning', 'error', 'reminders', 'chat'];
  final positions = [
    QueuePosition.topRight,
    QueuePosition.bottomRight,
    QueuePosition.topLeft,
  ];
  final knownIds = <String>[];
  final trace = <String>[];
  var nextId = 0;

  for (var step = 0; step < steps; step++) {
    final op = rng.nextInt(100);

    if (op < 34 || knownIds.isEmpty) {
      // Dispatch a varied notification (cascade actions, priorities, permanent)
      final id = 'm_${seed}_${nextId++}';
      knownIds.add(id);
      if (knownIds.length > 36) {
        knownIds.removeAt(0);
      }
      final channel = channels[rng.nextInt(channels.length)];
      final permanent = rng.nextInt(5) == 0;
      final actionsChoice = rng.nextInt(5);
      final List<NotificationAction>? actions = switch (actionsChoice) {
        0 => null, // inherit channel defaultActions
        1 => const [], // suppress channel defaultActions
        2 => [
            Button(
              label: rng.nextBool()
                  ? 'ACT $step'
                  : 'Very Long Notification Button $step For Wrapping Check',
              emphasis: NotificationActionEmphasis.values[
                  rng.nextInt(NotificationActionEmphasis.values.length)],
              dismissOnPressed: rng.nextBool(),
              onPressed: () {},
            ),
          ],
        3 => [
            Reply(onSubmitted: (final _) {}),
            const Pin(),
          ],
        _ => const [
            Snooze.presets([Duration(seconds: 1), Duration(minutes: 2)]),
          ],
      };

      final NotificationPriority priority = NotificationPriority
          .values[rng.nextInt(NotificationPriority.values.length)];
      final QueuePosition? targetPos =
          rng.nextInt(3) == 0 ? positions[rng.nextInt(positions.length)] : null;

      trace.add('step $step: show($id, ch=$channel, perm=$permanent)');
      controller.show(
        AppNotification(
          id: id,
          title: rng.nextInt(4) == 0 ? null : 'Title $id',
          message: rng.nextInt(6) == 0
              ? 'Long monkey payload #$step for testing text wrapping and '
                  'single/multi-line bounds under random layout updates'
              : 'Msg $step ($id)',
          channelName: channel,
          priority: priority,
          permanent: permanent,
          groupKey: channel == 'chat' ? 'thread_${step % 2}' : null,
          dismissDuration: permanent
              ? null
              : Duration(milliseconds: 900 + rng.nextInt(2500)),
          actions: actions,
        ),
        targetPosition: targetPos,
      );
    } else if (op < 50) {
      // Update or updateWith an existing notification
      final id = _pickActiveOrKnownId(rng, controller, knownIds);
      trace.add('step $step: update($id)');
      if (rng.nextBool()) {
        controller.update(
          id,
          message: 'Updated @ $step ($id)',
          priority: rng.nextBool() ? NotificationPriority.high : null,
          actions: rng.nextBool()
              ? [Button(label: 'UPDATED $step', onPressed: () {})]
              : null,
          resetTimer: rng.nextBool(),
        );
      } else {
        controller.updateWith(
          id,
          (final cur) => cur.copyWith(
            title: 'Tx $step',
            message: 'Transform @ $step',
          ),
        );
      }
    } else if (op < 64) {
      // Toggle Pin or unpin
      final id = _pickActiveOrKnownId(rng, controller, knownIds);
      final doPin = rng.nextBool();
      trace.add('step $step: ${doPin ? 'pinById' : 'unpinById'}($id)');
      if (doPin) {
        controller.pinById(id);
      } else {
        controller.unpinById(id);
      }
    } else if (op < 74) {
      // Snooze or relocate
      final id = _pickActiveOrKnownId(rng, controller, knownIds);
      if (rng.nextBool()) {
        final ms = 400 + rng.nextInt(1200);
        trace.add('step $step: snoozeById($id, ${ms}ms)');
        controller.snoozeById(id, Duration(milliseconds: ms));
      } else {
        final target = positions[rng.nextInt(positions.length)];
        trace.add('step $step: relocateById($id -> ${target.name})');
        controller.relocateById(id, target);
      }
    } else if (op < 84) {
      // Pause / resume queue or all
      final pos = positions[rng.nextInt(positions.length)];
      if (rng.nextBool()) {
        trace.add('step $step: pauseQueue(${pos.name})');
        controller.pauseQueue(pos);
      } else {
        trace.add('step $step: resumeQueue(${pos.name})');
        controller.resumeQueue(pos);
      }
      if (rng.nextInt(6) == 0) {
        trace.add('step $step: resumeAll()');
        controller.resumeAll();
      }
    } else if (op < 94) {
      // Dismiss by id, newest, or group
      final mode = rng.nextInt(3);
      if (mode == 0) {
        final id = _pickActiveOrKnownId(rng, controller, knownIds);
        trace.add('step $step: dismissById($id)');
        controller.dismissById(id);
      } else if (mode == 1) {
        trace.add('step $step: dismissNewest()');
        controller.dismissNewest();
      } else {
        trace.add('step $step: dismissGroup(thread_0)');
        controller.dismissGroup('thread_0');
      }
    } else {
      // Resize viewport between compact and desktop dimensions
      final size = rng.nextBool()
          ? const Size(390, 760)
          : Size(1024 + rng.nextInt(400).toDouble(), 860);
      trace.add('step $step: resize($size)');
      await tester.binding.setSurfaceSize(size);
    }

    // Advance clock with irregular ticks to exercise mid-animation states
    final advanceMs = switch (rng.nextInt(4)) {
      0 => 16,
      1 => 75,
      2 => 190,
      _ => 420,
    };
    await tester.pump(Duration(milliseconds: advanceMs));

    _assertMonkeyInvariants(
      tester,
      controller,
      seed: seed,
      step: step,
      trace: trace,
    );
  }

  // Resume all stasis and flush snoozes + remaining active/pending cards
  controller.resumeAll();
  await tester.pump(const Duration(seconds: 3));
  controller.dismissAll(clearBacklog: true);
  await tester.pumpAndSettle(const Duration(seconds: 3));
  controller.dismissAll(clearBacklog: true);
  await tester.pumpAndSettle();

  expect(
    tester.takeException(),
    isNull,
    reason: 'Uncaught exception during teardown (seed=$seed)',
  );
  expect(
    controller.activeNotifications,
    isEmpty,
    reason: 'Active notifications leaked after flush (seed=$seed)',
  );
  expect(
    controller.pendingNotifications,
    isEmpty,
    reason: 'Pending backlog leaked after flush (seed=$seed)',
  );
  expect(events.whereType<NotificationQueued>(), isNotEmpty);
}

String _pickActiveOrKnownId(
  final Random rng,
  final NotificationController controller,
  final List<String> knownIds,
) {
  final active = controller.activeNotifications;
  if (active.isNotEmpty && rng.nextInt(4) != 0) {
    return active[rng.nextInt(active.length)].id;
  }
  return knownIds[rng.nextInt(knownIds.length)];
}

void _assertMonkeyInvariants(
  final WidgetTester tester,
  final NotificationController controller, {
  required final int seed,
  required final int step,
  required final List<String> trace,
}) {
  final recentTrace =
      trace.length > 12 ? trace.sublist(trace.length - 12) : trace;
  final contextInfo = 'seed=$seed, step=$step\nRecent:\n'
      '${recentTrace.join('\n')}';

  final dynamic err = tester.takeException();
  expect(err, isNull, reason: 'Flutter exception ($contextInfo): $err');

  final active = controller.activeNotifications;
  final pending = controller.pendingNotifications;

  final activeIds = active.map((final w) => w.id).toList();
  final pendingIds = pending.map((final w) => w.id).toList();

  expect(
    activeIds.toSet().length,
    equals(activeIds.length),
    reason: 'Duplicate active notification IDs ($contextInfo)',
  );
  expect(
    pendingIds.toSet().length,
    equals(pendingIds.length),
    reason: 'Duplicate pending notification IDs ($contextInfo)',
  );
  expect(
    activeIds.toSet().intersection(pendingIds.toSet()),
    isEmpty,
    reason: 'ID simultaneously active and pending ($contextInfo)',
  );
}
