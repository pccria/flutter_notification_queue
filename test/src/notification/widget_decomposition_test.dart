import 'package:flutter/material.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/core/core.dart';
import 'package:flutter_notification_queue/src/notification/notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationProgressBar', () {
    testWidgets(
      'renders LinearProgressIndicator when animation provided and not '
      'expanded',
      (final tester) async {
        final controller = AnimationController(
          vsync: const TestVSync(),
          value: 0.5,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationProgressBar(
                animation: controller,
                foregroundColor: Colors.blue,
                backgroundColor: Colors.grey,
                isExpanded: false,
              ),
            ),
          ),
        );

        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        final indicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(indicator.value, equals(0.5));
        controller.dispose();
      },
    );

    testWidgets('hides when animation is null', (final tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: NotificationProgressBar(
              animation: null,
              foregroundColor: Colors.blue,
              backgroundColor: Colors.grey,
            ),
          ),
        ),
      );

      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('hides when isExpanded is true', (final tester) async {
      final controller = AnimationController(
        vsync: const TestVSync(),
        value: 0.5,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: NotificationProgressBar(
              animation: controller,
              foregroundColor: Colors.blue,
              backgroundColor: Colors.grey,
              isExpanded: true,
            ),
          ),
        ),
      );

      expect(find.byType(LinearProgressIndicator), findsNothing);
      controller.dispose();
    });
  });

  group('NotificationCardHeader', () {
    testWidgets(
      'renders title and triggers onToggleExpanded and onDismiss',
      (final tester) async {
        var toggled = false;
        var dismissed = false;
        final opacityNotifier = ValueNotifier<double>(1.0);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationCardHeader(
                title: 'Test Header',
                hasTitle: true,
                isExpanded: false,
                verticalDirection: VerticalDirection.down,
                foregroundColor: Colors.black,
                onToggleExpanded: () {
                  toggled = true;
                },
                onDismiss: () {
                  dismissed = true;
                },
                closeButtonOpacity: opacityNotifier,
              ),
            ),
          ),
        );

        expect(find.text('Test Header'), findsOneWidget);
        expect(find.byIcon(Icons.expand_more), findsOneWidget);
        expect(find.byIcon(Icons.close), findsOneWidget);

        await tester.tap(find.byIcon(Icons.expand_more));
        expect(toggled, isTrue);

        await tester.tap(find.byIcon(Icons.close));
        expect(dismissed, isTrue);

        opacityNotifier.dispose();
      },
    );

    testWidgets(
      'reverses expand chevron for verticalDirection up',
      (final tester) async {
        final opacityNotifier = ValueNotifier<double>(1.0);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationCardHeader(
                title: 'Up Queue',
                hasTitle: true,
                isExpanded: false,
                verticalDirection: VerticalDirection.up,
                foregroundColor: Colors.black,
                onToggleExpanded: () {},
                onDismiss: () {},
                closeButtonOpacity: opacityNotifier,
              ),
            ),
          ),
        );

        expect(find.byIcon(Icons.expand_less), findsOneWidget);
        opacityNotifier.dispose();
      },
    );
  });

  group('NotificationCardActions', () {
    testWidgets(
      'renders nothing when actions list is empty',
      (final tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationCardActions(
                actions: const [],
                isPinned: false,
                foregroundColor: Colors.black,
                onAction: (final _) {},
                onSnoozeDuration: (final _, final __) {},
                onReplySubmitted: (final _, final __) {},
              ),
            ),
          ),
        );

        expect(find.byType(TextButton), findsNothing);
      },
    );

    testWidgets(
      'renders button, pin, snooze actions and fires callbacks on tap',
      (final tester) async {
        NotificationAction? tappedAction;
        final actions = [
          Button(
            label: 'Action 1',
            onPressed: () {},
          ),
          const Pin(),
          const Snooze(),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationCardActions(
                actions: actions,
                isPinned: false,
                foregroundColor: Colors.black,
                onAction: (final a) {
                  tappedAction = a;
                },
                onSnoozeDuration: (final _, final __) {},
                onReplySubmitted: (final _, final __) {},
              ),
            ),
          ),
        );

        expect(find.text('Action 1'), findsOneWidget);
        expect(find.text('Pin'), findsOneWidget);
        expect(find.text('Snooze'), findsOneWidget);

        await tester.tap(find.text('Action 1'));
        expect(tappedAction, equals(actions[0]));

        await tester.tap(find.text('Pin'));
        expect(tappedAction, equals(actions[1]));
      },
    );
  });

  group('NotificationSwipeDismissible', () {
    testWidgets(
      'instantiates DraggableTransitions wrapping NotificationWidget',
      (final tester) async {
        final coordinator = QueueCoordinator(
          configuration: ConfigurationManager(
            queues: {const NotificationQueue()},
          ),
        );
        final notification = NotificationWidget(
          message: 'Hello Swipe',
          coordinator: coordinator,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: NotificationSwipeDismissible(
                notification: notification,
              ),
            ),
          ),
        );

        expect(find.byType(NotificationSwipeDismissible), findsOneWidget);
        expect(find.byType(DraggableTransitions), findsOneWidget);
        coordinator.dispose();
      },
    );
  });
}
