part of 'notification.dart';

/// Dismissal countdown progress bar rendered at the base of a notification
/// card.
class NotificationProgressBar extends StatelessWidget {
  const NotificationProgressBar({
    required this.animation,
    required this.foregroundColor,
    required this.backgroundColor,
    this.isExpanded = false,
    this.minHeight = 2.0,
    this.padding = const EdgeInsetsGeometry.only(right: 4, left: 4),
    super.key,
  });

  /// The progress animation driving this indicator in `[0.0, 1.0]`.
  final Animation<double>? animation;

  /// The active progress bar indicator color.
  final Color foregroundColor;

  /// The track background color.
  final Color backgroundColor;

  /// Whether the parent card is expanded. When true, the progress bar is
  /// hidden.
  final bool isExpanded;

  /// Height of the progress bar track. Defaults to 2.0 logical pixels.
  final double minHeight;

  /// Inset padding around the progress bar. Defaults to 4px horizontal padding.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(final BuildContext context) {
    final anim = animation;
    if (anim == null || isExpanded) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: anim,
      builder: (final context, final child) => Padding(
        padding: padding,
        child: LinearProgressIndicator(
          minHeight: minHeight,
          valueColor: AlwaysStoppedAnimation<Color>(
            foregroundColor.withValues(alpha: 0.5),
          ),
          backgroundColor: backgroundColor,
          value: anim.value,
        ),
      ),
    );
  }
}
