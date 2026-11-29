part of 'notification.dart';

/// Action bar rendered inside a notification card displaying the action button.
class NotificationCardActions extends StatelessWidget {
  const NotificationCardActions({
    required this.action,
    required this.foregroundColor,
    required this.onAction,
    this.actionTextStyle,
    super.key,
  });

  /// Optional action attached to the notification.
  final NotificationAction? action;

  /// Ambient foreground color for text.
  final Color foregroundColor;

  /// Action tap dispatcher.
  final void Function(NotificationAction action) onAction;

  /// Optional style override for action button text.
  final TextStyle? actionTextStyle;

  @override
  Widget build(final BuildContext context) {
    final currentAction = action;
    if (currentAction == null) {
      return const SizedBox.shrink();
    }

    return Container(
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: TextButton(
        focusNode: currentAction.focusNode,
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          visualDensity: VisualDensity.compact,
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadiusGeometry.circular(4),
            ),
          ),
        ),
        onPressed: () => onAction(currentAction),
        child: Text(
          currentAction.label ?? 'Action',
          style: actionTextStyle ??
              Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: foregroundColor,
                  ),
        ),
      ),
    );
  }
}
