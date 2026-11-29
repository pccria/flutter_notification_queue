part of 'notification.dart';

/// Creates an action for [NotificationWidget].
///
/// [NotificationWidget] **will be dismissed**
/// after [onPressed] callback is executed.
/// ```dart
/// NotificationAction.button(
///   label: 'Text',
///   onPressed: () {},
/// )
/// ```
class NotificationAction {
  const NotificationAction._({
    required this.label,
    required this.onPressed,
    required this.type,
    this.focusNode,
  });

  /// Creates a buttoned action.
  factory NotificationAction.button({
    required final String label,
    required final void Function() onPressed,
    final FocusNode? focusNode,
  }) =>
      NotificationAction._(
        label: label,
        onPressed: onPressed,
        type: NotificationActionType.button,
        focusNode: focusNode,
      );

  /// Action label text.
  final String? label;

  /// Action callback executed when triggered.
  final void Function() onPressed;

  /// Action type of [NotificationActionType].
  final NotificationActionType type;

  /// Optional [FocusNode] for keyboard focus traversal.
  final FocusNode? focusNode;
}

/// Type of action for [NotificationWidget].
enum NotificationActionType {
  button,
}
