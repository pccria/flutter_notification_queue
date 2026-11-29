part of 'core.dart';

/// Internal host contract implemented by [QueueCoordinator] to provide
/// [QueueRelocationEngine] with access to queue states, initialization queues,
/// and lifecycle coordination.
@internal
abstract interface class QueueRelocationHost {
  /// Resolves the active [NotificationWidget] with [id] if mounted.
  NotificationWidget? resolveActiveWidget(final String id);

  /// Retrieves the mounted [QueueWidgetState] for [position], if any.
  QueueWidgetState? getQueueState(final QueuePosition position);

  /// Locates the [QueuePosition] currently hosting the card with [id].
  QueuePosition findPositionForNotificationId(
    final String id, {
    required final QueuePosition fallback,
  });

  /// Drains any pending notifications from [fromPosition] (both mounted
  /// state backlog and unmounted initialization queues), excluding [excludeId].
  List<NotificationWidget> drainPendingForMigration(
    final QueuePosition fromPosition, {
    required final String excludeId,
  });

  /// Retrieves active sibling notifications in [fromPosition], excluding
  /// [excludeId].
  List<NotificationWidget> getActiveSiblings(
    final QueuePosition fromPosition, {
    required final String excludeId,
  });

  /// Removes [notification] from its source queue or initialization queue.
  bool removeFromSource(
    final QueuePosition fromPosition,
    final NotificationWidget notification,
  );

  /// Transfers [migrated] into [toPosition], either by inserting at
  /// [targetIndex], enqueuing into active state, or staging in initialization
  /// queue and mounting.
  void insertIntoTarget({
    required final QueuePosition toPosition,
    required final NotificationWidget migrated,
    required final NotificationQueue targetQueue,
    final int? targetIndex,
  });

  /// Updates configuration mapping when a queue permanently migrates.
  void relocateConfiguration(
    final QueuePosition fromPosition,
    final QueuePosition toPosition,
  );

  /// Reorders [notification] within its current queue.
  void reorderWidget(
    final NotificationWidget notification,
    final int targetIndex,
  );

  /// Brings [position] to the top of the z-order overlay stack.
  void bringToFront(final QueuePosition position);

  /// Re-enqueues [notification] into the queue pipeline.
  void queueNotification(final NotificationWidget notification);

  /// Broadcasts an event across the event controller.
  void emitEvent(final NotificationEvent event);
}

/// Orchestrates cross-queue relocation, slot targeting, permanent queue
/// redirection, and drag interaction focus tracking.
///
/// Extracted from [QueueCoordinator] as part of the v0.8.0 delegate
/// decomposition.
@internal
final class QueueRelocationEngine {
  /// Creates a [QueueRelocationEngine] bound to [host].
  QueueRelocationEngine({required final QueueRelocationHost host})
      : _host = host;

  final QueueRelocationHost _host;

  final _interactionFocusNotifier =
      ValueNotifier<({QueuePosition source, QueuePosition? target})?>(null);

  bool _isDisposed = false;

  /// Whether this relocation engine has been disposed.
  bool get isDisposed => _isDisposed;

  /// Tracks the active drag-and-drop source and hovered target queue so
  /// overlapping stacks can dynamically adjust z-order and dimming.
  ValueListenable<({QueuePosition source, QueuePosition? target})?>
      get interactionFocus => _interactionFocusNotifier;

  /// Updates the active interaction focus, bringing the hovered mounted queue
  /// above siblings in z-order.
  void setInteractionFocus({
    required final QueuePosition source,
    final QueuePosition? target,
  }) {
    if (_isDisposed) {
      return;
    }
    final next = (source: source, target: target);
    if (_interactionFocusNotifier.value == next) {
      return;
    }
    _interactionFocusNotifier.value = next;
    _host.bringToFront(target ?? source);
  }

  /// Clears the active interaction focus if set.
  void clearInteractionFocus() {
    if (!_isDisposed && _interactionFocusNotifier.value != null) {
      _interactionFocusNotifier.value = null;
    }
  }

  /// Moves the notification with [id] to [newPosition], optionally inserting
  /// at [targetIndex].
  void relocateById(
    final String id,
    final QueuePosition newPosition, {
    final int? targetIndex,
  }) {
    final activeWidget = _host.resolveActiveWidget(id);
    if (activeWidget != null) {
      moveWidget(
        activeWidget,
        toPosition: newPosition,
        targetIndex: targetIndex,
      );
    }
  }

  /// Moves the notification described by [notification] to [newPosition],
  /// optionally inserting at [targetIndex].
  void relocate(
    final AppNotification notification,
    final QueuePosition newPosition, {
    final int? targetIndex,
  }) {
    final id = notification.id;
    if (id != null) {
      relocateById(id, newPosition, targetIndex: targetIndex);
    }
  }

  /// Moves [notification] (by widget reference) to [newPosition].
  ///
  /// Used internally by gesture plugins.
  NotificationWidget? relocateWidget(
    final NotificationWidget notification,
    final QueuePosition newPosition, {
    final bool permanent = false,
    final bool migrateSiblings = true,
  }) =>
      moveWidget(
        notification,
        toPosition: newPosition,
        permanent: permanent,
        migrateSiblings: migrateSiblings,
      );

  /// Atomically moves [notification] to [toPosition], optionally inserting at
  /// [targetIndex].
  ///
  /// If [fromPosition == toPosition]:
  ///   Executes in-place reordering within the same queue if [targetIndex] is
  ///   provided.
  /// If [fromPosition != toPosition]:
  ///   Synchronously transfers the card from the source queue into
  ///   [toPosition] at [targetIndex] (or enqueues if null), and emits
  ///   [NotificationRelocated].
  /// If [permanent] is true, migrates remaining siblings to [toPosition].
  NotificationWidget? moveWidget(
    final NotificationWidget notification, {
    required final QueuePosition toPosition,
    final int? targetIndex,
    final bool permanent = false,
    final bool migrateSiblings = true,
  }) {
    if (_isDisposed) {
      return null;
    }

    final notificationQueue = notification.queue;
    NotificationWidget? newNotification;
    final QueuePosition fromPosition = _host.findPositionForNotificationId(
      notification.id,
      fallback: notificationQueue.position,
    );

    // ── Same-Queue Move (In-Place Reorder) ───────────────────────────────────
    if (fromPosition == toPosition) {
      if (targetIndex != null) {
        _host.reorderWidget(notification, targetIndex);
      }
      return notification;
    }

    // ── Cross-Queue Relocation ──────────────────────────────────────────────
    bool isPermanent = permanent;
    if (!isPermanent) {
      for (final behavior in [
        notificationQueue.longPressDragBehavior,
        notificationQueue.dragBehavior,
      ]) {
        if (behavior
            case Relocate(permanent: true) ||
                ReorderAndRelocate(permanent: true)) {
          isPermanent = true;
          break;
        }
      }
    }

    // Capture sibling notifications before removing the dragged card.
    // In permanent relocation, ALL notifications (active and pending) migrate.
    final pendingToMigrate = <NotificationWidget>[];
    final activeToMigrate = <NotificationWidget>[];

    if (isPermanent && migrateSiblings) {
      pendingToMigrate.addAll(
        _host.drainPendingForMigration(
          fromPosition,
          excludeId: notification.id,
        ),
      );
      activeToMigrate.addAll(
        _host.getActiveSiblings(
          fromPosition,
          excludeId: notification.id,
        ),
      );
    }

    // 1. Remove from source
    final bool removed = _host.removeFromSource(fromPosition, notification);

    // 2. Add to target if removed
    if (removed) {
      final targetQueue = toPosition.generateQueueFrom(notification.queue);
      final migrated = notification.copyToQueue(targetQueue);
      newNotification = migrated;

      _host.insertIntoTarget(
        toPosition: toPosition,
        migrated: migrated,
        targetQueue: targetQueue,
        targetIndex: targetIndex,
      );

      if (isPermanent && migrateSiblings) {
        _host
          ..relocateConfiguration(fromPosition, toPosition)
          ..emitEvent(
            QueuePositionRelocated(
              from: fromPosition,
              to: toPosition,
              permanent: true,
            ),
          );

        // Migrate all remaining active notifications in this queue
        for (final sibling in activeToMigrate) {
          moveWidget(
            sibling,
            toPosition: toPosition,
            permanent: false,
            migrateSiblings: false,
          );
        }

        // Migrate all pending notifications to the new queue
        WidgetsBinding.instance.addPostFrameCallback((final _) {
          for (final pending in pendingToMigrate) {
            final targetPending = pending.copyToQueue(targetQueue);
            _host
              ..emitEvent(
                NotificationRelocated(
                  notification: targetPending,
                  from: fromPosition,
                  to: toPosition,
                ),
              )
              ..queueNotification(targetPending);
          }
        });
      }

      _host.emitEvent(
        NotificationRelocated(
          notification: newNotification,
          from: fromPosition,
          to: toPosition,
          toIndex: targetIndex,
        ),
      );
    }

    return newNotification;
  }

  /// Disposes the underlying focus notifier and releases references.
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _interactionFocusNotifier.dispose();
  }
}
