import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/core/core.dart';
import 'package:flutter_notification_queue/src/notification/notification.dart';
import 'package:flutter_notification_queue/src/notification_queue/notification_queue.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeQueueRelocationHost implements QueueRelocationHost {
  final events = <NotificationEvent>[];
  final broughtToFront = <QueuePosition>[];
  final reorderedWidgets = <(NotificationWidget, int)>[];
  final removedFromSource = <(QueuePosition, String)>[];
  final insertedIntoTarget = <(QueuePosition, String, int?)>[];
  final relocatedConfigurations = <(QueuePosition, QueuePosition)>[];
  final queuedNotifications = <NotificationWidget>[];

  NotificationWidget? activeWidgetToResolve;
  QueuePosition positionToFind = QueuePosition.topRight;
  bool removeResult = true;
  List<NotificationWidget> pendingToDrain = [];
  List<NotificationWidget> activeSiblings = [];

  @override
  NotificationWidget? resolveActiveWidget(final String id) =>
      activeWidgetToResolve;

  @override
  QueueWidgetState? getQueueState(final QueuePosition position) => null;

  @override
  QueuePosition findPositionForNotificationId(
    final String id, {
    required final QueuePosition fallback,
  }) =>
      positionToFind;

  @override
  List<NotificationWidget> drainPendingForMigration(
    final QueuePosition fromPosition, {
    required final String excludeId,
  }) =>
      pendingToDrain;

  @override
  List<NotificationWidget> getActiveSiblings(
    final QueuePosition fromPosition, {
    required final String excludeId,
  }) =>
      activeSiblings;

  @override
  bool removeFromSource(
    final QueuePosition fromPosition,
    final NotificationWidget notification,
  ) {
    removedFromSource.add((fromPosition, notification.id));
    return removeResult;
  }

  @override
  void insertIntoTarget({
    required final QueuePosition toPosition,
    required final NotificationWidget migrated,
    required final NotificationQueue targetQueue,
    final int? targetIndex,
  }) {
    insertedIntoTarget.add((toPosition, migrated.id, targetIndex));
  }

  @override
  void relocateConfiguration(
    final QueuePosition fromPosition,
    final QueuePosition toPosition,
  ) {
    relocatedConfigurations.add((fromPosition, toPosition));
  }

  @override
  void reorderWidget(
    final NotificationWidget notification,
    final int targetIndex,
  ) {
    reorderedWidgets.add((notification, targetIndex));
  }

  @override
  void bringToFront(final QueuePosition position) {
    broughtToFront.add(position);
  }

  @override
  void queueNotification(final NotificationWidget notification) {
    queuedNotifications.add(notification);
  }

  @override
  void emitEvent(final NotificationEvent event) {
    events.add(event);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('QueueRelocationEngine', () {
    late _FakeQueueRelocationHost host;
    late QueueRelocationEngine engine;

    setUp(() {
      host = _FakeQueueRelocationHost();
      engine = QueueRelocationEngine(host: host);
    });

    tearDown(() {
      engine.dispose();
    });

    group('Interaction Focus', () {
      test('initial interactionFocus is null', () {
        expect(engine.interactionFocus.value, isNull);
        expect(engine.isDisposed, isFalse);
      });

      test('setInteractionFocus updates focus and brings target to front', () {
        engine.setInteractionFocus(
          source: QueuePosition.topRight,
          target: QueuePosition.topLeft,
        );

        expect(
          engine.interactionFocus.value,
          (source: QueuePosition.topRight, target: QueuePosition.topLeft),
        );
        expect(host.broughtToFront, [QueuePosition.topLeft]);
      });

      test('setInteractionFocus without target brings source to front', () {
        engine.setInteractionFocus(source: QueuePosition.bottomLeft);

        expect(
          engine.interactionFocus.value,
          (source: QueuePosition.bottomLeft, target: null),
        );
        expect(host.broughtToFront, [QueuePosition.bottomLeft]);
      });

      test('setInteractionFocus is idempotent for identical target', () {
        engine
          ..setInteractionFocus(source: QueuePosition.topRight)
          ..setInteractionFocus(source: QueuePosition.topRight);

        expect(host.broughtToFront, [QueuePosition.topRight]);
      });

      test('clearInteractionFocus resets focus to null', () {
        engine
          ..setInteractionFocus(source: QueuePosition.topRight)
          ..clearInteractionFocus();

        expect(engine.interactionFocus.value, isNull);
      });

      test('safely no-ops after disposal', () {
        engine.dispose();
        expect(engine.isDisposed, isTrue);

        engine
          ..setInteractionFocus(source: QueuePosition.topRight)
          ..clearInteractionFocus()
          ..dispose();
      });
    });

    group('Movement & Relocation', () {
      NotificationWidget createSampleWidget({
        required final String id,
        final QueuePosition position = QueuePosition.topRight,
        final DragBehavior dragBehavior = const Dismiss(),
      }) {
        final queue = NotificationQueue(
          position: position,
          dragBehavior: dragBehavior,
        );
        return NotificationWidget(
          id: id,
          title: 'Test Notification',
          message: 'Testing engine',
          dragBehavior: dragBehavior,
        ).copyToQueue(queue);
      }

      test('same-queue move delegates to host.reorderWidget', () {
        final widget = createSampleWidget(id: 'item-1');
        host.positionToFind = QueuePosition.topRight;

        final result = engine.moveWidget(
          widget,
          toPosition: QueuePosition.topRight,
          targetIndex: 2,
        );

        expect(result, same(widget));
        expect(host.reorderedWidgets, hasLength(1));
        expect(host.reorderedWidgets.first.$1.id, 'item-1');
        expect(host.reorderedWidgets.first.$2, 2);
        expect(host.removedFromSource, isEmpty);
      });

      test('cross-queue move removes from source and inserts into target', () {
        final widget = createSampleWidget(id: 'item-2');
        host.positionToFind = QueuePosition.topRight;

        final result = engine.moveWidget(
          widget,
          toPosition: QueuePosition.topLeft,
          targetIndex: 0,
        );

        expect(result, isNotNull);
        expect(result!.id, 'item-2');
        expect(result.queue.position, QueuePosition.topLeft);
        expect(host.removedFromSource, [(QueuePosition.topRight, 'item-2')]);
        expect(host.insertedIntoTarget, [(QueuePosition.topLeft, 'item-2', 0)]);

        final relocatedEvent =
            host.events.whereType<NotificationRelocated>().firstOrNull;
        expect(relocatedEvent, isNotNull);
        expect(relocatedEvent!.from, QueuePosition.topRight);
        expect(relocatedEvent.to, QueuePosition.topLeft);
        expect(relocatedEvent.toIndex, 0);
      });

      test('permanent relocation migrates configuration and siblings',
          () async {
        final widget = createSampleWidget(
          id: 'lead-item',
          dragBehavior: Relocate.to(
            {QueuePosition.bottomLeft},
            permanent: true,
          ),
        );
        final sibling = createSampleWidget(id: 'sibling-item');
        host
          ..positionToFind = QueuePosition.topRight
          ..activeSiblings = [sibling];

        engine.moveWidget(
          widget,
          toPosition: QueuePosition.bottomLeft,
        );

        expect(host.relocatedConfigurations, [
          (QueuePosition.topRight, QueuePosition.bottomLeft),
        ]);

        final posRelocatedEvent =
            host.events.whereType<QueuePositionRelocated>().firstOrNull;
        expect(posRelocatedEvent, isNotNull);
        expect(posRelocatedEvent!.from, QueuePosition.topRight);
        expect(posRelocatedEvent.to, QueuePosition.bottomLeft);
        expect(posRelocatedEvent.permanent, isTrue);

        // Active sibling moved
        expect(
          host.insertedIntoTarget.map((final t) => t.$2).toList(),
          containsAll(['lead-item', 'sibling-item']),
        );
      });

      test('relocateById delegates to moveWidget when resolved', () {
        final widget = createSampleWidget(id: 'lookup-id');
        host
          ..activeWidgetToResolve = widget
          ..positionToFind = QueuePosition.topRight;

        engine.relocateById(
          'lookup-id',
          QueuePosition.topLeft,
          targetIndex: 1,
        );

        expect(host.removedFromSource, [(QueuePosition.topRight, 'lookup-id')]);
        expect(
          host.insertedIntoTarget,
          [(QueuePosition.topLeft, 'lookup-id', 1)],
        );
      });
    });
  });
}
