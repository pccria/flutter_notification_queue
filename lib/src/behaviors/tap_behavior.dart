part of 'behaviors.dart';

/// Defines the tap interaction behavior for notifications.
///
/// Set at the `NotificationQueue` level to establish a default for all
/// notifications in that queue. Individual `AppNotification` payloads can
/// override this via `AppNotification.tapBehavior`.
///
/// Available behaviors:
/// - [TapToDismiss] — tapping dismisses the notification (default)
/// - [TapToExpand] — tapping toggles the expanded/collapsed state
/// - [TapToAct] — tapping fires a developer-provided callback
/// - [TapDisabled] — tapping produces no effect
sealed class TapBehavior {
  /// Base constructor for [TapBehavior] variants.
  const TapBehavior();
}

/// Tapping the notification dismisses it.
///
/// This is the default behavior on `NotificationQueue`.
final class TapToDismiss extends TapBehavior {
  /// Creates a tap-to-dismiss behavior.
  const TapToDismiss();
}

/// Tapping the notification toggles its expanded/collapsed state.
///
/// When active, the entire card surface becomes the expand/collapse affordance,
/// providing a much larger touch target than the chevron button alone.
/// The expand button remains as an explicit alternative.
///
/// The notification is **not** dismissed on tap.
final class TapToExpand extends TapBehavior {
  /// Creates a tap-to-expand behavior.
  const TapToExpand();
}

/// Tapping the notification fires a developer-provided callback.
///
/// When [dismissOnAct] is `true` (the default), the notification dismisses
/// automatically after [onTap] runs. Set `dismissOnAct: false` to keep the
/// notification on screen and manage dismissal manually via its handle.
///
/// Example:
/// ```dart
/// controller.show(
///   AppNotification(
///     message: 'Review required',
///     tapBehavior: TapToAct(
///       onTap: openDetailSheet,
///       dismissOnAct: true,
///     ),
///   ),
/// );
/// ```
final class TapToAct extends TapBehavior {
  /// Creates a tap-to-act behavior that invokes [onTap].
  const TapToAct({
    required this.onTap,
    this.dismissOnAct = true,
  });

  /// Called when the user taps the notification.
  final VoidCallback onTap;

  /// Whether the notification should be dismissed automatically after [onTap]
  /// fires.
  ///
  /// Defaults to `true` to align with standard mobile and desktop operating
  /// system behavior, where taking action on a notification card dismisses it
  /// from the screen.
  final bool dismissOnAct;
}

/// Tapping the notification produces no effect.
///
/// Use this when the notification card is purely informational and should not
/// respond to user taps at all.
final class TapDisabled extends TapBehavior {
  /// Creates a tap-disabled behavior.
  const TapDisabled();
}
