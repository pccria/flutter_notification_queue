part of 'notification.dart';

/// Header area of a notification card displaying the expand toggle, title,
/// and dismiss button.
class NotificationCardHeader extends StatelessWidget {
  const NotificationCardHeader({
    required this.title,
    required this.isExpanded,
    required this.verticalDirection,
    required this.foregroundColor,
    required this.onToggleExpanded,
    required this.onDismiss,
    required this.closeButtonOpacity,
    this.titleTextStyle,
    this.hasTitle = false,
    super.key,
  });

  /// The header title text.
  final String? title;

  /// Whether the card is currently expanded.
  final bool isExpanded;

  /// Whether the queue grows upwards or downwards (determines expand chevron
  /// orientation).
  final VerticalDirection verticalDirection;

  /// Ambient foreground color for icons and title.
  final Color foregroundColor;

  /// Callback when the header area or expand button is tapped.
  final VoidCallback onToggleExpanded;

  /// Callback when the close button is pressed.
  final VoidCallback onDismiss;

  /// ValueListenable controlling close button hover opacity `[0.0..1.0]`.
  final ValueListenable<double> closeButtonOpacity;

  /// Optional style override for the title text.
  final TextStyle? titleTextStyle;

  /// Whether a valid non-empty title exists.
  final bool hasTitle;

  @override
  Widget build(final BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: 4,
        children: [
          Expanded(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggleExpanded,
                child: LayoutBuilder(
                  builder: (final context, final constraints) {
                    final maxW = constraints.maxWidth;
                    if (maxW < 16) {
                      return const SizedBox.shrink();
                    }
                    final buttonSize = maxW < 36.0 ? maxW : 36.0;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: buttonSize,
                          height: 36,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: _buildExpandButton(),
                          ),
                        ),
                        if (hasTitle && maxW >= 56) ...[
                          const SizedBox(width: 4),
                          Expanded(
                            child: _buildTitle(context),
                          ),
                        ] else ...[
                          const Spacer(),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
          _buildCloseButton(),
        ],
      );

  Widget _buildExpandButton() {
    final isBottom = verticalDirection == VerticalDirection.up;
    final expandMoreIcon = isBottom ? Icons.expand_less : Icons.expand_more;
    final expandLessIcon = isBottom ? Icons.expand_more : Icons.expand_less;
    return SizedBox.square(
      dimension: 36,
      child: Center(
        child: IconButton(
          alignment: AlignmentGeometry.center,
          padding: EdgeInsets.zero,
          tooltip: isExpanded ? 'Collapse' : 'Expand',
          icon: Icon(
            isExpanded ? expandLessIcon : expandMoreIcon,
            color: foregroundColor,
          ),
          visualDensity: VisualDensity.compact,
          onPressed: onToggleExpanded,
        ),
      ),
    );
  }

  Widget _buildTitle(final BuildContext context) => hasTitle
      ? Directionality(
          textDirection: Utils.estimateDirectionOfText(title ?? ''),
          child: Text(
            title ?? '',
            style: titleTextStyle ??
                Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: foregroundColor,
                      fontWeight: FontWeight.bold,
                    ),
            maxLines: isExpanded ? 5 : null,
            overflow: TextOverflow.ellipsis,
          ),
        )
      : const SizedBox.shrink();

  Widget _buildCloseButton() => SizedBox.square(
        dimension: 36,
        child: ValueListenableBuilder<double>(
          valueListenable: closeButtonOpacity,
          builder: (final context, final opacity, final child) => ExcludeFocus(
            excluding: opacity == 0.0,
            child: IgnorePointer(
              ignoring: opacity == 0.0,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                opacity: opacity,
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  tooltip: 'Dismiss',
                  onPressed: onDismiss,
                  iconSize: 18,
                  icon: Icon(
                    Icons.close,
                    color: foregroundColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
