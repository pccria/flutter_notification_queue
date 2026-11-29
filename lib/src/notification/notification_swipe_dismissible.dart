part of 'notification.dart';

/// Wraps a [NotificationWidget] with swipe-to-dismiss gesture handling and
/// animated egress transitions.
///
/// Under the hood, this delegates to [DraggableTransitions] to provide gesture
/// resolution, multi-queue spatial reordering/relocation, and egress dismissal.
class NotificationSwipeDismissible extends StatelessWidget {
  const NotificationSwipeDismissible({
    required this.notification,
    this.hapticFeedbackOnStart = true,
    super.key,
  });

  /// The notification card widget being wrapped.
  final NotificationWidget notification;

  /// Whether to trigger haptic feedback when a drag gesture begins.
  final bool hapticFeedbackOnStart;

  @override
  Widget build(final BuildContext context) => DraggableTransitions(
        notification: notification,
        hapticFeedbackOnStart: hapticFeedbackOnStart,
      );
}
