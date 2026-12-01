import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/notification/notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationAction Sealed Hierarchy & Footer UX', () {
    late NotificationController controller;

    setUp(() {
      controller = NotificationController(
        channels: {
          const NotificationChannel(
            name: 'test',
            position: QueuePosition.topRight,
            defaultDismissDuration: Duration(seconds: 5),
          ),
          const NotificationChannel(
            name: 'reminders',
            position: QueuePosition.topRight,
            defaultActions: [
              Pin(),
              Snooze(duration: Duration(minutes: 5)),
            ],
          ),
        },
        queues: {
          const NotificationQueue(position: QueuePosition.topRight),
        },
      );
    });

    tearDown(() {
      controller.dispose();
    });

    Widget buildHost() => MaterialApp(
          builder: (final context, final child) => NotificationScope(
            controller: controller,
            child: child!,
          ),
          home: const Scaffold(body: Center(child: Text('Home'))),
        );

    Future<void> pumpEntrance(final WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
    }

    testWidgets(
      'Button dismisses by default and keeps card open when '
      'dismissOnPressed is false',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        var copyCount = 0;
        var closeCount = 0;

        controller.show(
          AppNotification(
            message: 'Invoice #90210',
            permanent: true,
            actions: [
              Button(
                label: 'Copy ID',
                icon: const Icon(Icons.copy),
                dismissOnPressed: false,
                onPressed: () => copyCount++,
              ),
              Button(
                label: 'Done',
                emphasis: NotificationActionEmphasis.primary,
                onPressed: () => closeCount++,
              ),
            ],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Copy ID'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);

        // Non-dismissing button preserves card
        await tester.tap(find.text('Copy ID'));
        await tester.pumpAndSettle();
        expect(copyCount, equals(1));
        expect(find.text('Invoice #90210'), findsOneWidget);

        // Dismissing button triggers callback and dismisses card
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(closeCount, equals(1));
        expect(find.text('Invoice #90210'), findsNothing);
      },
    );

    testWidgets(
      'Pin action toggles pinned state in-place without dismissing',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        final events = <NotificationEvent>[];
        final sub = controller.events.listen(events.add);
        addTearDown(sub.cancel);

        var hookCalled = 0;
        controller.show(
          AppNotification(
            id: 'pin-target',
            message: 'Pinnable notice',
            channelName: 'test',
            actions: [
              Pin(
                unpinLabel: 'Unlock',
                onPressed: () => hookCalled++,
              ),
            ],
          ),
        );
        await pumpEntrance(tester);

        expect(find.text('Pin'), findsOneWidget);

        await tester.tap(find.text('Pin'));
        await tester.pumpAndSettle();

        expect(hookCalled, equals(1));
        expect(find.text('Unlock'), findsOneWidget);
        expect(events.whereType<NotificationPinned>(), isNotEmpty);

        // Toggle back to unpinned -> timed card renders again
        await tester.tap(find.text('Unlock'));
        await pumpEntrance(tester);
        expect(hookCalled, equals(2));
        expect(find.text('Pin'), findsOneWidget);
        expect(events.whereType<NotificationUnpinned>(), isNotEmpty);
      },
    );

    testWidgets(
      'Snooze without presets snoozes immediately and invokes onSnoozed',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        Duration? snoozedDuration;
        controller.show(
          AppNotification(
            id: 'instant-snooze',
            message: 'Standup soon',
            channelName: 'test',
            actions: [
              Snooze(
                duration: const Duration(seconds: 2),
                onSnoozed: (final d) => snoozedDuration = d,
              ),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Snooze'));
        await tester.pumpAndSettle();

        expect(snoozedDuration, equals(const Duration(seconds: 2)));
        expect(find.text('Standup soon'), findsNothing);

        // Advances past 2s -> snoozed card returns
        await tester.pump(const Duration(seconds: 2));
        await pumpEntrance(tester);
        expect(find.text('Standup soon'), findsOneWidget);
      },
    );

    testWidgets(
      'Snooze with presets expands inline picker, pauses timer, and supports '
      'cancel or commit',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        Duration? chosenDuration;
        controller.show(
          AppNotification(
            id: 'preset-snooze',
            message: 'Meeting reminder',
            channelName: 'test',
            dismissDuration: const Duration(seconds: 2),
            actions: [
              Snooze(
                presets: const [
                  Duration(minutes: 5),
                  Duration(hours: 1),
                ],
                onSnoozed: (final d) => chosenDuration = d,
              ),
              const Pin(),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Snooze'));
        await pumpEntrance(tester);

        // Inline picker replaced footer buttons and paused dismiss timer
        expect(find.text('5m'), findsOneWidget);
        expect(find.text('1h'), findsOneWidget);
        expect(find.text('Pin'), findsNothing);

        final widgetState = tester.state<NotificationWidgetState>(
          find.byType(NotificationWidget),
        );
        expect(widgetState.pauseReasons, contains(TimerPauseReason.action));

        // Advancing past 2s does not dismiss while picker is open
        await tester.pump(const Duration(seconds: 3));
        await tester.pump();
        expect(find.text('Meeting reminder'), findsOneWidget);

        // Cancel restores original footer buttons and clears pause token
        await tester.tap(find.byTooltip('Cancel'));
        await pumpEntrance(tester);
        expect(find.text('Pin'), findsOneWidget);
        expect(find.text('5m'), findsNothing);
        expect(
          widgetState.pauseReasons,
          isNot(contains(TimerPauseReason.action)),
        );

        // Open picker again and commit 5m preset
        await tester.tap(find.text('Snooze'));
        await pumpEntrance(tester);
        await tester.tap(find.text('5m'));
        await tester.pumpAndSettle();

        expect(chosenDuration, equals(const Duration(minutes: 5)));
        expect(find.text('Meeting reminder'), findsNothing);
      },
    );

    testWidgets(
      'Reply expands inline TextField, pauses timer, ignores card shortcuts '
      'while typing, and submits cleanly',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        String? submittedText;
        controller.show(
          AppNotification(
            id: 'reply-card',
            title: 'Alex',
            message: 'Ready to ship?',
            channelName: 'test',
            dismissDuration: const Duration(seconds: 3),
            actions: [
              Reply(
                onSubmitted: (final text) => submittedText = text,
              ),
              const Pin(),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Reply'));
        await pumpEntrance(tester);

        expect(find.byType(TextField), findsOneWidget);
        expect(find.text('Pin'), findsNothing);

        final widgetState = tester.state<NotificationWidgetState>(
          find.byType(NotificationWidget),
        );
        expect(widgetState.pauseReasons, contains(TimerPauseReason.action));

        // Enter text containing 'e', 'p', 's' + test Backspace key event
        await tester.enterText(find.byType(TextField), '  epste ');
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        // Still visible and NOT expanded/pinned/snoozed by 'e'/'p'/'s'
        expect(find.text('Ready to ship?'), findsOneWidget);
        expect(widgetState.isExpanded.value, isFalse);

        // Submit reply via Send button
        await tester.tap(find.byIcon(Icons.send_rounded));
        await tester.pumpAndSettle();

        expect(submittedText, equals('epste'));
        expect(find.text('Ready to ship?'), findsNothing);
      },
    );

    testWidgets(
      'NotificationChannel.defaultActions cascades and can be suppressed',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        // Inherits channel defaults (Pin + Snooze)
        controller.show(
          const AppNotification(
            id: 'inherits-defaults',
            message: 'Inherited reminder',
            channelName: 'reminders',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pin'), findsOneWidget);
        expect(find.text('Snooze'), findsOneWidget);

        // Explicit empty list suppresses channel defaults
        controller.show(
          const AppNotification(
            id: 'suppresses-defaults',
            message: 'Clean alert',
            channelName: 'reminders',
            actions: [],
          ),
        );
        await tester.pumpAndSettle();

        final cleanCardFinder = find.ancestor(
          of: find.text('Clean alert'),
          matching: find.byType(NotificationWidget),
        );
        expect(
          find.descendant(
            of: cleanCardFinder,
            matching: find.byType(NotificationCardActions),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: cleanCardFinder, matching: find.text('Pin')),
          findsNothing,
        );
      },
    );
  });
}
