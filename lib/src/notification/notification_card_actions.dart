part of 'notification.dart';

/// Action bar rendered inside a notification card displaying footer actions,
/// including inline snooze preset pickers and inline reply composers.
class NotificationCardActions extends StatefulWidget {
  /// Creates a notification footer action bar.
  const NotificationCardActions({
    required this.actions,
    required this.isPinned,
    required this.foregroundColor,
    required this.onAction,
    required this.onSnoozeDuration,
    required this.onReplySubmitted,
    this.onInlineActiveChanged,
    this.actionTextStyle,
    super.key,
  });

  /// Interactive actions displayed in the card footer.
  final List<NotificationAction> actions;

  /// Whether the parent card is currently pinned.
  final bool isPinned;

  /// Ambient foreground color for text, icons, and input borders.
  final Color foregroundColor;

  /// Callback invoked when a resting action button is pressed.
  final void Function(NotificationAction action) onAction;

  /// Callback invoked when a preset duration is selected in a [Snooze] picker.
  final void Function(Snooze action, Duration duration) onSnoozeDuration;

  /// Callback invoked when a reply is submitted from an inline [Reply] field.
  final void Function(Reply action, String text) onReplySubmitted;

  /// Notifies the parent card when inline interaction opens or closes so it
  /// can toggle `TimerPauseReason.action`.
  final void Function({required bool active})? onInlineActiveChanged;

  /// Optional style override for action button text.
  final TextStyle? actionTextStyle;

  @override
  State<NotificationCardActions> createState() =>
      _NotificationCardActionsState();
}

class _NotificationCardActionsState extends State<NotificationCardActions> {
  NotificationAction? _activeInlineAction;
  final TextEditingController _replyController = TextEditingController();

  @override
  void didUpdateWidget(covariant final NotificationCardActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeInlineAction != null &&
        !widget.actions.contains(_activeInlineAction)) {
      _activeInlineAction = null;
      _replyController.clear();
      widget.onInlineActiveChanged?.call(active: false);
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _enterInline(final NotificationAction action) {
    if (action is Reply) {
      _replyController.clear();
    }
    setState(() => _activeInlineAction = action);
    widget.onInlineActiveChanged?.call(active: true);
  }

  void _exitInline() {
    if (_activeInlineAction == null) {
      return;
    }
    _replyController.clear();
    setState(() => _activeInlineAction = null);
    widget.onInlineActiveChanged?.call(active: false);
  }

  void _submitReply(final Reply action) {
    final text = _replyController.text.trim();
    if (text.isEmpty) {
      return;
    }
    _exitInline();
    widget.onReplySubmitted(action, text);
  }

  @override
  Widget build(final BuildContext context) {
    if (widget.actions.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget child = switch (_activeInlineAction) {
      final Snooze snooze => _buildSnoozePicker(context, snooze),
      final Reply reply => _buildReplyComposer(context, reply),
      _ => _buildActionRow(context),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: AlignmentDirectional.centerEnd,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 160),
          switchInCurve: Curves.easeOut,
          switchOutCurve: Curves.easeIn,
          child: child,
        ),
      ),
    );
  }

  Widget _buildActionRow(final BuildContext context) => Container(
        key: const ValueKey<String>('actions_row'),
        alignment: AlignmentDirectional.centerEnd,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: widget.actions
              .map((final a) => _buildActionButton(context, a))
              .toList(),
        ),
      );

  Widget _buildActionButton(
    final BuildContext context,
    final NotificationAction action,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color effectiveColor = switch (action.emphasis) {
      NotificationActionEmphasis.destructive => colorScheme.error,
      NotificationActionEmphasis.primary ||
      NotificationActionEmphasis.standard =>
        widget.foregroundColor,
    };

    final (String label, Widget? defaultIcon) = switch (action) {
      Button(:final label) => (label, null),
      Pin(:final label, :final unpinLabel) => (
          widget.isPinned ? (unpinLabel ?? 'Unpin') : (label ?? 'Pin'),
          Icon(
            widget.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
            size: 15,
            color: effectiveColor,
          ),
        ),
      Snooze(:final label) => (
          label ?? 'Snooze',
          Icon(
            Icons.snooze_rounded,
            size: 15,
            color: effectiveColor,
          ),
        ),
      Reply(:final label) => (
          label,
          Icon(
            Icons.reply_rounded,
            size: 15,
            color: effectiveColor,
          ),
        ),
    };

    final Widget? leadingIcon = action.icon != null
        ? IconTheme.merge(
            data: IconThemeData(size: 15, color: effectiveColor),
            child: action.icon!,
          )
        : defaultIcon;

    final baseTextStyle = widget.actionTextStyle ??
        Theme.of(context).textTheme.labelMedium?.copyWith(
              color: effectiveColor,
              fontWeight: action.emphasis == NotificationActionEmphasis.primary
                  ? FontWeight.w700
                  : null,
            );

    final Widget content = leadingIcon != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leadingIcon,
              const SizedBox(width: 4),
              Text(label, style: baseTextStyle),
            ],
          )
        : Text(label, style: baseTextStyle);

    final Color? fillColor = switch (action.emphasis) {
      NotificationActionEmphasis.primary =>
        widget.foregroundColor.withValues(alpha: 0.14),
      NotificationActionEmphasis.destructive =>
        colorScheme.error.withValues(alpha: 0.12),
      NotificationActionEmphasis.standard => null,
    };

    return TextButton(
      focusNode: action.focusNode,
      style: ButtonStyle(
        backgroundColor:
            fillColor != null ? WidgetStatePropertyAll(fillColor) : null,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
        visualDensity: VisualDensity.compact,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ),
      onPressed: () {
        if (action is Snooze && action.presets.isNotEmpty) {
          _enterInline(action);
        } else if (action is Reply) {
          _enterInline(action);
        } else {
          widget.onAction(action);
        }
      },
      child: content,
    );
  }

  Widget _buildSnoozePicker(
    final BuildContext context,
    final Snooze snooze,
  ) {
    final textStyle = widget.actionTextStyle ??
        Theme.of(context).textTheme.labelMedium?.copyWith(
              color: widget.foregroundColor,
              fontWeight: FontWeight.w600,
            );

    return CallbackShortcuts(
      key: const ValueKey<String>('snooze_picker'),
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): _exitInline,
      },
      child: Container(
        alignment: AlignmentDirectional.centerEnd,
        child: Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final preset in snooze.presets)
              TextButton(
                style: ButtonStyle(
                  backgroundColor: WidgetStatePropertyAll(
                    widget.foregroundColor.withValues(alpha: 0.12),
                  ),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  ),
                  visualDensity: VisualDensity.compact,
                  minimumSize: const WidgetStatePropertyAll(Size(0, 28)),
                  shape: WidgetStatePropertyAll(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                onPressed: () {
                  _exitInline();
                  widget.onSnoozeDuration(snooze, preset);
                },
                child: Text(_formatDuration(preset), style: textStyle),
              ),
            IconButton(
              tooltip: 'Cancel',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(width: 28, height: 28),
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              color: widget.foregroundColor.withValues(alpha: 0.75),
              icon: const Icon(Icons.close_rounded),
              onPressed: _exitInline,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyComposer(
    final BuildContext context,
    final Reply reply,
  ) =>
      CallbackShortcuts(
        key: const ValueKey<String>('reply_composer'),
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _exitInline,
        },
        child: Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 2),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _replyController,
                  autofocus: true,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (final _) => _submitReply(reply),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: widget.foregroundColor,
                      ),
                  cursorColor: widget.foregroundColor,
                  decoration: InputDecoration(
                    hintText: reply.hintText,
                    hintStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: widget.foregroundColor.withValues(alpha: 0.55),
                        ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    filled: true,
                    fillColor: widget.foregroundColor.withValues(alpha: 0.08),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(
                        color: widget.foregroundColor.withValues(alpha: 0.25),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(
                        color: widget.foregroundColor.withValues(alpha: 0.25),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(6),
                      borderSide: BorderSide(
                        color: widget.foregroundColor.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: reply.sendLabel,
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints.tightFor(width: 30, height: 30),
                visualDensity: VisualDensity.compact,
                iconSize: 17,
                color: widget.foregroundColor,
                icon: const Icon(Icons.send_rounded),
                onPressed: () => _submitReply(reply),
              ),
              IconButton(
                tooltip: 'Cancel',
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints.tightFor(width: 28, height: 28),
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                color: widget.foregroundColor.withValues(alpha: 0.75),
                icon: const Icon(Icons.close_rounded),
                onPressed: _exitInline,
              ),
            ],
          ),
        ),
      );

  static String _formatDuration(final Duration duration) {
    if (duration.inDays > 0 && duration.inHours % 24 == 0) {
      return '${duration.inDays}d';
    }
    if (duration.inHours > 0 && duration.inMinutes % 60 == 0) {
      return '${duration.inHours}h';
    }
    if (duration.inMinutes > 0 && duration.inSeconds % 60 == 0) {
      return '${duration.inMinutes}m';
    }
    return '${duration.inSeconds}s';
  }
}
