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
              Snooze.presets(
                const [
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

    testWidgets(
      'Escape closes inline Snooze preset picker and resumes auto-dismiss',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        controller.show(
          const AppNotification(
            id: 'snooze-escape',
            message: 'Backup reminder',
            channelName: 'test',
            dismissDuration: Duration(seconds: 2),
            actions: [
              Snooze.presets([
                Duration(minutes: 5),
                Duration(minutes: 15),
              ]),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Snooze'));
        await pumpEntrance(tester);

        expect(find.text('5m'), findsOneWidget);
        final state = tester.state<NotificationWidgetState>(
          find.byType(NotificationWidget),
        );
        expect(state.pauseReasons, contains(TimerPauseReason.action));

        // Escape should close the focused inline picker without dismissing card
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpEntrance(tester);

        expect(find.text('Backup reminder'), findsOneWidget);
        expect(find.text('5m'), findsNothing);
        expect(find.text('Snooze'), findsOneWidget);
        expect(state.pauseReasons, isNot(contains(TimerPauseReason.action)));

        // Auto-dismiss should complete normally now
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('Backup reminder'), findsNothing);
      },
    );

    testWidgets(
      'Escape closes inline Reply composer without dismissing notification',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        controller.show(
          AppNotification(
            id: 'reply-escape',
            message: 'Ping from QA',
            channelName: 'test',
            permanent: true,
            actions: [
              Reply(onSubmitted: (final _) {}),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Reply'));
        await pumpEntrance(tester);

        expect(find.byType(TextField), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpEntrance(tester);

        expect(find.text('Ping from QA'), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        expect(find.text('Reply'), findsOneWidget);
      },
    );

    testWidgets(
      'controller.update replacing actions exits active inline Reply '
      'and resumes auto-dismiss',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        controller.show(
          AppNotification(
            id: 'reply-update',
            message: 'Message from Sam',
            channelName: 'test',
            dismissDuration: const Duration(seconds: 2),
            actions: [
              Reply(onSubmitted: (final _) {}),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Reply'));
        await pumpEntrance(tester);

        expect(find.byType(TextField), findsOneWidget);
        final state = tester.state<NotificationWidgetState>(
          find.byType(NotificationWidget),
        );
        expect(state.pauseReasons, contains(TimerPauseReason.action));

        // Replace actions via update() while composer is active
        controller.update(
          'reply-update',
          actions: [
            Button(label: 'Archived', onPressed: () {}),
          ],
        );
        await pumpEntrance(tester);

        expect(find.byType(TextField), findsNothing);
        expect(find.text('Archived'), findsOneWidget);
        expect(state.pauseReasons, isNot(contains(TimerPauseReason.action)));

        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text('Message from Sam'), findsNothing);
      },
    );

    testWidgets(
      'controller.update preserves custom contextMenuBuilder',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        controller.show(
          AppNotification(
            id: 'ctx-preserve',
            message: 'Original body',
            channelName: 'test',
            permanent: true,
            contextMenuBuilder: (final _, final __, final ___) => [
              const PopupMenuItem<void>(child: Text('Custom Context Item')),
            ],
          ),
        );
        await pumpEntrance(tester);

        controller.update('ctx-preserve', message: 'Updated body');
        await tester.pumpAndSettle();

        final cardWidget = tester.widget<NotificationWidget>(
          find.byType(NotificationWidget),
        );
        expect(cardWidget.contextMenuBuilder, isNotNull);
        expect(cardWidget.toAppNotification().contextMenuBuilder, isNotNull);
      },
    );

    testWidgets(
      'rapid Snooze -> Escape -> Snooze cross-fade avoids shared FocusNode '
      'conflict and preserves card focus on Escape',
      (final tester) async {
        await tester.pumpWidget(buildHost());

        controller.show(
          const AppNotification(
            id: 'rapid-toggle',
            message: 'Rapid toggle test',
            channelName: 'test',
            permanent: true,
            actions: [
              Snooze.presets([Duration(minutes: 5)]),
            ],
          ),
        );
        await pumpEntrance(tester);

        // Open, Escape during transition, and immediately re-open
        await tester.tap(find.text('Snooze'));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 50));

        // Re-open while previous inline picker may still be fading out
        await tester.tap(find.text('Snooze').last);
        await pumpEntrance(tester);

        expect(find.text('5m'), findsOneWidget);

        // Exit via Escape and verify card holds focus so Delete dismisses it
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await pumpEntrance(tester);
        expect(find.text('5m'), findsNothing);

        final state = tester.state<NotificationWidgetState>(
          find.byType(NotificationWidget),
        );
        expect(state.isFocused, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(find.text('Rapid toggle test'), findsNothing);
      },
    );

    test(
      'Snooze.presets asserts when an empty preset list is provided',
      () {
        expect(
          () => Snooze.presets(const []),
          throwsAssertionError,
        );
      },
    );

    testWidgets(
      'Reply composer disables Send button when input is empty or whitespace',
      (final tester) async {
        String? submittedText;
        await tester.pumpWidget(buildHost());

        controller.show(
          AppNotification(
            id: 'reply-empty-disable',
            message: 'Message with reply',
            channelName: 'test',
            permanent: true,
            actions: [
              Reply(onSubmitted: (final text) => submittedText = text),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Reply'));
        await pumpEntrance(tester);

        final sendFinder = find.widgetWithIcon(IconButton, Icons.send_rounded);
        expect(sendFinder, findsOneWidget);
        expect(tester.widget<IconButton>(sendFinder).onPressed, isNull);

        await tester.enterText(find.byType(TextField), '   ');
        await tester.pump();
        expect(tester.widget<IconButton>(sendFinder).onPressed, isNull);

        await tester.enterText(find.byType(TextField), 'Hello!');
        await tester.pump();
        expect(tester.widget<IconButton>(sendFinder).onPressed, isNotNull);

        await tester.tap(sendFinder);
        await tester.pumpAndSettle();
        expect(submittedText, equals('Hello!'));
      },
    );

    testWidgets(
      'Snooze preset picker focuses first chip directly on open',
      (final tester) async {
        Duration? chosenDuration;
        await tester.pumpWidget(buildHost());

        controller.show(
          AppNotification(
            id: 'snooze-first-focus',
            message: 'Focus first chip',
            channelName: 'test',
            permanent: true,
            actions: [
              Snooze.presets(
                const [Duration(minutes: 5), Duration(minutes: 15)],
                onSnoozed: (final d) => chosenDuration = d,
              ),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Snooze'));
        await pumpEntrance(tester);

        final firstChipText = tester.element(find.text('5m'));
        final primaryFocus = FocusManager.instance.primaryFocus;
        expect(primaryFocus, isNotNull);
        expect(
          FocusScope.of(firstChipText).focusedChild,
          equals(primaryFocus),
        );
        expect(
          find.descendant(
            of: find
                .byElementPredicate((final e) => e == primaryFocus!.context),
            matching: find.text('5m'),
          ),
          findsOneWidget,
        );

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(chosenDuration, equals(const Duration(minutes: 5)));
      },
    );

    testWidgets(
      'shared FocusNode on channel defaultActions avoids attachment assertion',
      (final tester) async {
        final sharedFocusNode = FocusNode();
        addTearDown(sharedFocusNode.dispose);

        final sharedController = NotificationController(
          channels: {
            NotificationChannel(
              name: 'shared_focus',
              position: QueuePosition.topRight,
              defaultActions: [
                Button(
                  label: 'Shared',
                  focusNode: sharedFocusNode,
                  onPressed: () {},
                ),
              ],
            ),
          },
          queues: {
            const NotificationQueue(position: QueuePosition.topRight),
          },
        );
        addTearDown(sharedController.dispose);

        await tester.pumpWidget(
          MaterialApp(
            builder: (final context, final child) => NotificationScope(
              controller: sharedController,
              child: child!,
            ),
            home: const Scaffold(body: Center(child: Text('Home'))),
          ),
        );

        final first = sharedController.show(
          const AppNotification(
            id: 'shared-1',
            message: 'First shared',
            channelName: 'shared_focus',
            permanent: true,
          ),
        );
        sharedController.show(
          const AppNotification(
            id: 'shared-2',
            message: 'Second shared',
            channelName: 'shared_focus',
            permanent: true,
          ),
        );
        await pumpEntrance(tester);

        expect(tester.takeException(), isNull);
        expect(find.text('Shared'), findsNWidgets(2));

        // Removing the first card releases ownership cleanly on teardown.
        first.dismiss();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'in-place handle.update preserves open Reply draft and new callback',
      (final tester) async {
        String? firstReply;
        String? updatedReply;
        await tester.pumpWidget(buildHost());

        final handle = controller.show(
          AppNotification(
            id: 'reply-update-preserve',
            message: 'Initial message',
            channelName: 'test',
            permanent: true,
            actions: [
              Reply(onSubmitted: (final text) => firstReply = text),
            ],
          ),
        );
        await pumpEntrance(tester);

        await tester.tap(find.text('Reply'));
        await pumpEntrance(tester);

        await tester.enterText(find.byType(TextField), 'Draft in progress');
        await tester.pump();

        // Update message and rebuild actions list with a fresh Reply instance.
        handle.update(
          message: 'Updated message',
          actions: [
            Reply(onSubmitted: (final text) => updatedReply = text),
          ],
        );
        await tester.pump();

        expect(find.text('Updated message'), findsOneWidget);
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(field.controller?.text, equals('Draft in progress'));

        await tester.tap(find.widgetWithIcon(IconButton, Icons.send_rounded));
        await tester.pumpAndSettle();
        expect(firstReply, isNull);
        expect(updatedReply, equals('Draft in progress'));
      },
    );
  });
}
