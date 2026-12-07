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
    this.onRestoreCardFocus,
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

  /// Optional callback invoked when `Escape` closes an active inline action
  /// so keyboard focus returns cleanly to the parent card.
  final VoidCallback? onRestoreCardFocus;

  /// Optional style override for action button text.
  final TextStyle? actionTextStyle;

  @override
  State<NotificationCardActions> createState() =>
      _NotificationCardActionsState();
}

class _NotificationCardActionsState extends State<NotificationCardActions> {
  static final Logger _logger = Logger.get('fnq.NotificationActions');
  static final Map<FocusNode, _NotificationCardActionsState>
      _activeFocusOwners = {};

  final Set<FocusNode> _claimedFocusNodes = <FocusNode>{};
  final Set<FocusNode> _warnedFocusNodes = <FocusNode>{};
  NotificationAction? _activeInlineAction;
  int _inlineSession = 0;

  @override
  void didUpdateWidget(covariant final NotificationCardActions oldWidget) {
    super.didUpdateWidget(oldWidget);
    _releaseStaleFocusNodes();
    final active = _activeInlineAction;
    if (active == null || widget.actions.contains(active)) {
      return;
    }
    final replacement = _findMatchingInlineAction(
      active,
      oldWidget.actions,
      widget.actions,
    );
    if (replacement != null) {
      // Preserve the mounted inline widget key and typed draft across
      // controller.update(...) rebuilds that reconstruct NotificationActions.
      _activeInlineAction = replacement;
      return;
    }
    _activeInlineAction = null;
    _inlineSession++;
    widget.onInlineActiveChanged?.call(active: false);
  }

  @override
  void dispose() {
    _releaseAllFocusNodes();
    super.dispose();
  }

  void _releaseStaleFocusNodes() {
    final currentNodes = widget.actions.map((final a) => a.focusNode).toSet();
    final stale = _claimedFocusNodes
        .where((final n) => !currentNodes.contains(n))
        .toList();
    for (final node in stale) {
      if (_activeFocusOwners[node] == this) {
        _activeFocusOwners.remove(node);
      }
      _claimedFocusNodes.remove(node);
      _warnedFocusNodes.remove(node);
    }
  }

  void _releaseAllFocusNodes() {
    for (final node in _claimedFocusNodes) {
      if (_activeFocusOwners[node] == this) {
        _activeFocusOwners.remove(node);
      }
    }
    _claimedFocusNodes.clear();
    _warnedFocusNodes.clear();
  }

  FocusNode? _resolveActionFocusNode(
    final FocusNode? node,
    final Set<FocusNode> seenThisBuild,
  ) {
    if (node == null) {
      return null;
    }
    final alreadySeenInCard = !seenThisBuild.add(node);
    final owner = _activeFocusOwners[node];
    final ownedElsewhere = owner != null && owner != this && owner.mounted;
    if (alreadySeenInCard || ownedElsewhere) {
      if (_warnedFocusNodes.add(node)) {
        _logger.warning(
          'NotificationAction.focusNode is already attached to another '
          'active action control; falling back to an internal FocusNode. '
          'Avoid setting a shared FocusNode on '
          'NotificationChannel.defaultActions when multiple cards can '
          'render concurrently.',
        );
      }
      return null;
    }
    _activeFocusOwners[node] = this;
    _claimedFocusNodes.add(node);
    return node;
  }

  static bool _isInlineCompatible(
    final NotificationAction a,
    final NotificationAction b,
  ) =>
      switch ((a, b)) {
        (final Reply left, final Reply right) => left.label == right.label,
        (final Snooze left, final Snooze right) => left.presets.isNotEmpty &&
            right.presets.isNotEmpty &&
            left.label == right.label,
        _ => false,
      };

  static NotificationAction? _findMatchingInlineAction(
    final NotificationAction active,
    final List<NotificationAction> previousActions,
    final List<NotificationAction> nextActions,
  ) {
    var ordinal = 0;
    for (final action in previousActions) {
      if (identical(action, active)) {
        break;
      }
      if (_isInlineCompatible(active, action)) {
        ordinal++;
      }
    }
    final candidates = nextActions
        .where((final next) => _isInlineCompatible(active, next))
        .toList();
    if (candidates.isEmpty) {
      return null;
    }
    return ordinal < candidates.length ? candidates[ordinal] : candidates.first;
  }

  void _enterInline(final NotificationAction action) {
    if (!widget.actions.contains(action)) {
      return;
    }
    setState(() {
      _activeInlineAction = action;
      _inlineSession++;
    });
    widget.onInlineActiveChanged?.call(active: true);
  }

  void _exitInline({final bool restoreFocus = false}) {
    if (_activeInlineAction == null) {
      return;
    }
    setState(() {
      _activeInlineAction = null;
      _inlineSession++;
    });
    widget.onInlineActiveChanged?.call(active: false);
    if (restoreFocus) {
      widget.onRestoreCardFocus?.call();
    }
  }

  @override
  Widget build(final BuildContext context) {
    if (widget.actions.isEmpty) {
      return const SizedBox.shrink();
    }

    final Widget child = switch (_activeInlineAction) {
      final Snooze snooze => _InlineSnoozePicker(
          key: ValueKey<String>('snooze_picker_$_inlineSession'),
          snooze: snooze,
          foregroundColor: widget.foregroundColor,
          actionTextStyle: widget.actionTextStyle,
          onSelect: (final duration) {
            _exitInline();
            widget.onSnoozeDuration(snooze, duration);
          },
          onCancel: () => _exitInline(restoreFocus: true),
        ),
      final Reply reply => _InlineReplyComposer(
          key: ValueKey<String>('reply_composer_$_inlineSession'),
          reply: reply,
          foregroundColor: widget.foregroundColor,
          onSubmit: (final text) {
            _exitInline();
            widget.onReplySubmitted(reply, text);
          },
          onCancel: () => _exitInline(restoreFocus: true),
        ),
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

  Widget _buildActionRow(final BuildContext context) {
    final seenThisBuild = <FocusNode>{};
    return Container(
      key: ValueKey<String>('actions_row_$_inlineSession'),
      alignment: AlignmentDirectional.centerEnd,
      child: Wrap(
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 4,
        children: widget.actions
            .map((final a) => _buildActionButton(context, a, seenThisBuild))
            .toList(),
      ),
    );
  }

  Widget _buildActionButton(
    final BuildContext context,
    final NotificationAction action,
    final Set<FocusNode> seenThisBuild,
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
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: baseTextStyle,
                ),
              ),
            ],
          )
        : Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: baseTextStyle,
          );

    final Color? fillColor = switch (action.emphasis) {
      NotificationActionEmphasis.primary =>
        widget.foregroundColor.withValues(alpha: 0.14),
      NotificationActionEmphasis.destructive =>
        colorScheme.error.withValues(alpha: 0.12),
      NotificationActionEmphasis.standard => null,
    };

    return TextButton(
      focusNode: _resolveActionFocusNode(action.focusNode, seenThisBuild),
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

class _InlineSnoozePicker extends StatefulWidget {
  const _InlineSnoozePicker({
    required this.snooze,
    required this.foregroundColor,
    required this.onSelect,
    required this.onCancel,
    this.actionTextStyle,
    super.key,
  });

  final Snooze snooze;
  final Color foregroundColor;
  final TextStyle? actionTextStyle;
  final ValueChanged<Duration> onSelect;
  final VoidCallback onCancel;

  @override
  State<_InlineSnoozePicker> createState() => _InlineSnoozePickerState();
}

class _InlineSnoozePickerState extends State<_InlineSnoozePicker> {
  final FocusNode _firstPresetFocusNode =
      FocusNode(debugLabel: 'NotificationSnoozeFirstPreset');
  final FocusNode _cancelFocusNode =
      FocusNode(debugLabel: 'NotificationSnoozeCancel');
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((final _) {
      final targetNode = widget.snooze.presets.isNotEmpty
          ? _firstPresetFocusNode
          : _cancelFocusNode;
      if (mounted && !_completed && targetNode.canRequestFocus) {
        targetNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _firstPresetFocusNode.dispose();
    _cancelFocusNode.dispose();
    super.dispose();
  }

  void _select(final Duration duration) {
    if (_completed) {
      return;
    }
    setState(() => _completed = true);
    widget.onSelect(duration);
  }

  void _cancel() {
    if (_completed) {
      return;
    }
    setState(() => _completed = true);
    widget.onCancel();
  }

  @override
  Widget build(final BuildContext context) {
    final textStyle = widget.actionTextStyle ??
        Theme.of(context).textTheme.labelMedium?.copyWith(
              color: widget.foregroundColor,
              fontWeight: FontWeight.w600,
            );

    return IgnorePointer(
      ignoring: _completed,
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _cancel,
        },
        child: Container(
          alignment: AlignmentDirectional.centerEnd,
          child: Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              for (var i = 0; i < widget.snooze.presets.length; i++)
                TextButton(
                  focusNode: i == 0 ? _firstPresetFocusNode : null,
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
                  onPressed: () => _select(widget.snooze.presets[i]),
                  child: Text(
                    _NotificationCardActionsState._formatDuration(
                      widget.snooze.presets[i],
                    ),
                    style: textStyle,
                  ),
                ),
              IconButton(
                focusNode: _cancelFocusNode,
                tooltip: 'Cancel',
                padding: EdgeInsets.zero,
                constraints:
                    const BoxConstraints.tightFor(width: 28, height: 28),
                visualDensity: VisualDensity.compact,
                iconSize: 16,
                color: widget.foregroundColor.withValues(alpha: 0.75),
                icon: const Icon(Icons.close_rounded),
                onPressed: _cancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InlineReplyComposer extends StatefulWidget {
  const _InlineReplyComposer({
    required this.reply,
    required this.foregroundColor,
    required this.onSubmit,
    required this.onCancel,
    super.key,
  });

  final Reply reply;
  final Color foregroundColor;
  final ValueChanged<String> onSubmit;
  final VoidCallback onCancel;

  @override
  State<_InlineReplyComposer> createState() => _InlineReplyComposerState();
}

class _InlineReplyComposerState extends State<_InlineReplyComposer> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode(debugLabel: 'NotificationReplyField');
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((final _) {
      if (mounted && !_completed && _focusNode.canRequestFocus) {
        _focusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    if (_completed) {
      return;
    }
    final text = _controller.text.trim();
    if (text.isEmpty) {
      return;
    }
    setState(() => _completed = true);
    widget.onSubmit(text);
  }

  void _cancel() {
    if (_completed) {
      return;
    }
    setState(() => _completed = true);
    widget.onCancel();
  }

  @override
  Widget build(final BuildContext context) => IgnorePointer(
        ignoring: _completed,
        child: CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): _cancel,
          },
          child: Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 2),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (final _) => _submit(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: widget.foregroundColor,
                        ),
                    cursorColor: widget.foregroundColor,
                    decoration: InputDecoration(
                      hintText: widget.reply.hintText,
                      hintStyle: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(
                            color:
                                widget.foregroundColor.withValues(alpha: 0.55),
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
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _controller,
                  builder: (final _, final value, final __) {
                    final canSend = value.text.trim().isNotEmpty;
                    return IconButton(
                      tooltip: widget.reply.sendLabel,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints.tightFor(width: 30, height: 30),
                      visualDensity: VisualDensity.compact,
                      iconSize: 17,
                      color: widget.foregroundColor,
                      disabledColor:
                          widget.foregroundColor.withValues(alpha: 0.35),
                      icon: const Icon(Icons.send_rounded),
                      onPressed: canSend ? _submit : null,
                    );
                  },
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
                  onPressed: _cancel,
                ),
              ],
            ),
          ),
        ),
      );
}
