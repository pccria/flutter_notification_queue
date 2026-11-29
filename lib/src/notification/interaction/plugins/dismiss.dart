part of 'plugins.dart';

/// Gesture plugin implementing swipe-to-dismiss behavior.
class DismissGesturePlugin extends NotificationGesturePlugin {
  const DismissGesturePlugin({required this.behavior});

  final Dismiss behavior;

  @override
  void onDragStart(final DragGestureContext ctx) {
    final position = ctx.notification.queue.position;
    ctx.notification.effectiveCoordinator.bringToFront(position);
    ctx.notification.key.currentState?.pauseDismissTimer();
  }

  @override
  void onDragUpdate(
    final DragGestureContext ctx,
    final DragUpdateDetails details,
  ) {
    // Dismiss tracking handled by host FSM
  }

  @override
  void onDragEnd(
    final DragGestureContext ctx,
    final DraggableDetails details,
  ) {
    ctx.notification.key.currentState?.unfocus();
  }

  @override
  Widget buildFeedback(final DragGestureContext ctx) {
    final position = ctx.notification.queue.position;

    return EgressFeedbackOverlay(
      gestureState: ctx.gestureState,
      behavior: behavior,
      position: position,
      startData: ctx.dragStartData,
      child: ctx.notification,
    );
  }
}
