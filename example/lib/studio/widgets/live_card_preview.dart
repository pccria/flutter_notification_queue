import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';

import '../bloc/notification_bloc.dart';
import '../bloc/setup_bloc.dart';
import '../models/channel_setup.dart';
import '../models/queue_setup.dart';
import '../studio_theme.dart';

/// A reactive, live in-place preview of the current notification draft.
///
/// Reflects the exact 3-gear cascading theme resolution:
/// 1. **Queue Style**: Filled, Outlined, Flat, and glassmorphic opacity.
/// 2. **Channel Theme**: Color, icon, typography.
/// 3. **Notification Overrides**: Title, message, priority, accent tint,
///    action.
///
/// Operates purely as a presentational sandbox with zero dismiss timers
/// and zero queue side-effects.
class LiveCardPreview extends StatelessWidget {
  const LiveCardPreview({
    required this.setupState,
    required this.draft,
    super.key,
  });

  final SetupState setupState;
  final NotificationDraft draft;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = StudioTheme.colorScheme;
    final isDark = StudioTheme.isDark;

    // Resolve channel setup
    final channelSetup = setupState.setup.channels[draft.channelName] ??
        const ChannelSetup(name: 'default');
    final channel = channelSetup.toNotificationChannel();

    // Resolve target position and relocation
    final controller =
        NotificationScope.maybeOf(context) ?? setupState.controller;
    final targetPosition = draft.positionOverride ??
        channelSetup.position ??
        setupState.activeQueuePosition;
    final effectivePosition =
        controller.getEffectiveQueuePosition(targetPosition);
    final isRelocated = effectivePosition != targetPosition;

    // Resolve queue setup & style
    final queueSetup = setupState.setup.queues[effectivePosition] ??
        setupState.setup.queues[targetPosition];
    final queueStyle = queueSetup?.toQueueStyle() ?? const FilledQueueStyle();

    // Resolve theme cascade
    final theme = NotificationTheme.resolveWith(
      context,
      queueStyle,
      null,
      channel,
      draft.accentColorOverride,
    );

    final styleName = switch (queueStyle) {
      FilledQueueStyle() =>
        queueStyle.opacity < 1.0 ? 'FILLED (GLASS)' : 'FILLED',
      OutlinedQueueStyle() =>
        queueStyle.opacity < 1.0 ? 'OUTLINE (GLASS)' : 'OUTLINE',
      FlatQueueStyle() => queueStyle.opacity < 1.0 ? 'FLAT (GLASS)' : 'FLAT',
    };

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? colorScheme.surfaceContainerHighest.withValues(alpha: 0.3)
            : colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header Bar ──
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: colorScheme.primary,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: colorScheme.primary.withValues(alpha: 0.5),
                            blurRadius: 6,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'LIVE CARD PREVIEW',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _Badge(
                      label: styleName,
                      color: colorScheme.primary,
                    ),
                    _Badge(
                      label: isRelocated
                          ? '${targetPosition.name.toUpperCase()} ➔ '
                              '${effectivePosition.name.toUpperCase()}'
                          : targetPosition.name.toUpperCase(),
                      color: isRelocated ? Colors.amber : colorScheme.secondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),

          // ── Preview Viewport (Interactive Gesture Sandbox) ──
          Padding(
            padding: const EdgeInsets.all(14),
            child: _InteractiveGestureCanvas(
              theme: theme,
              draft: draft,
              channelSetup: channelSetup,
              channel: channel,
              queueSetup: queueSetup ?? const QueueSetup(),
              effectivePosition: effectivePosition,
            ),
          ),

          // ── Bottom Action Toolbar ──
          Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
            decoration: BoxDecoration(
              color: colorScheme.surface.withValues(alpha: 0.4),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(14),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: const Icon(Icons.bolt_rounded, size: 16),
                    label: Text(
                      defaultTargetPlatform == TargetPlatform.macOS
                          ? 'FIRE DRAFT (⌘↵)'
                          : 'FIRE DRAFT (Ctrl+↵)',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    onPressed: () {
                      context.read<NotificationBloc>().add(const FirePreview());
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: 'Reset Draft to Defaults',
                  child: IconButton.outlined(
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    onPressed: () {
                      context.read<NotificationBloc>().add(const ResetDraft());
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Interactive Gesture Sandbox ─────────────────────────────────────────────

class _InteractiveGestureCanvas extends StatefulWidget {
  const _InteractiveGestureCanvas({
    required this.theme,
    required this.draft,
    required this.channelSetup,
    required this.channel,
    required this.queueSetup,
    required this.effectivePosition,
  });

  final NotificationTheme theme;
  final NotificationDraft draft;
  final ChannelSetup channelSetup;
  final NotificationChannel channel;
  final QueueSetup queueSetup;
  final QueuePosition effectivePosition;

  @override
  State<_InteractiveGestureCanvas> createState() =>
      _InteractiveGestureCanvasState();
}

class _InteractiveGestureCanvasState extends State<_InteractiveGestureCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  Animation<double>? _springAnim;

  double _dragOffset = 0.0;
  bool _isDragging = false;
  String? _simulationBanner;
  Timer? _bannerTimer;

  static const double _threshold = 85.0;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(() {
        if (_springAnim != null) {
          setState(() {
            _dragOffset = _springAnim!.value;
          });
        }
      });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  ({bool allowLeft, bool allowRight, bool isDismiss, String? verticalHint})
      get _swipeCapabilities {
    final behavior = widget.queueSetup.dragBehaviorType;
    if (behavior != Dismiss) {
      return (
        allowLeft: false,
        allowRight: false,
        isDismiss: false,
        verticalHint: null,
      );
    }
    if (widget.draft.permanent) {
      return (
        allowLeft: false,
        allowRight: false,
        isDismiss: true,
        verticalHint: null,
      );
    }
    return switch (widget.queueSetup.dragDismissEgress) {
      DismissEgressOption.horizontal || DismissEgressOption.any => (
          allowLeft: true,
          allowRight: true,
          isDismiss: true,
          verticalHint: null,
        ),
      DismissEgressOption.outward => switch (widget.effectivePosition) {
          QueuePosition.topLeft ||
          QueuePosition.centerLeft ||
          QueuePosition.bottomLeft =>
            (
              allowLeft: true,
              allowRight: false,
              isDismiss: true,
              verticalHint: null,
            ),
          QueuePosition.topRight ||
          QueuePosition.centerRight ||
          QueuePosition.bottomRight =>
            (
              allowLeft: false,
              allowRight: true,
              isDismiss: true,
              verticalHint: null,
            ),
          QueuePosition.topCenter => (
              allowLeft: false,
              allowRight: false,
              isDismiss: true,
              verticalHint: '↑ SWIPE UP (OUTWARD)',
            ),
          QueuePosition.bottomCenter => (
              allowLeft: false,
              allowRight: false,
              isDismiss: true,
              verticalHint: '↓ SWIPE DOWN (OUTWARD)',
            ),
        },
    };
  }

  String get _behaviorLabel {
    final t = widget.queueSetup.dragBehaviorType;
    if (t == Reorder) {
      return 'REORDER';
    }
    if (t == Relocate) {
      return 'RELOCATE';
    }
    if (t == ReorderAndRelocate) {
      return 'REORDER + RELOCATE';
    }
    if (t == Disabled) {
      return 'DISABLED';
    }
    return 'DISMISS';
  }

  void _onHorizontalDragStart(final DragStartDetails details) {
    _animController.stop();
    setState(() {
      _isDragging = true;
      _simulationBanner = null;
    });
  }

  void _onHorizontalDragUpdate(final DragUpdateDetails details) {
    if (widget.queueSetup.dragBehaviorType == Disabled) {
      return;
    }
    setState(() {
      _dragOffset += details.delta.dx;
      // Damped resistance past 140px
      if (_dragOffset.abs() > 140.0) {
        final excess = _dragOffset.abs() - 140.0;
        final sign = _dragOffset.sign;
        _dragOffset = sign * (140.0 + excess * 0.35);
      }
    });
  }

  void _onHorizontalDragEnd(final DragEndDetails details) {
    setState(() => _isDragging = false);
    final caps = _swipeCapabilities;

    if (!caps.isDismiss) {
      if (_dragOffset.abs() >= _threshold) {
        _showBanner('$_behaviorLabel MODE (SNAP BACK)');
      }
      _springBack();
      return;
    }

    if (_dragOffset >= _threshold) {
      if (caps.allowRight) {
        _triggerOutcome(
          'SIMULATED: SWIPED RIGHT TO DISMISS',
          slideOutDx: 350.0,
        );
      } else {
        _showBlockedEgress();
      }
    } else if (_dragOffset <= -_threshold) {
      if (caps.allowLeft) {
        _triggerOutcome(
          'SIMULATED: SWIPED LEFT TO DISMISS',
          slideOutDx: -350.0,
        );
      } else {
        _showBlockedEgress();
      }
    } else {
      _springBack();
    }
  }

  void _showBlockedEgress() {
    if (widget.draft.permanent) {
      _showBanner('BLOCKED: CARD IS PERMANENT');
    } else {
      final egressName = widget.queueSetup.dragDismissEgress.name.toUpperCase();
      _showBanner('BLOCKED BY $egressName EGRESS');
    }
    _springBack();
  }

  void _showBanner(final String label) {
    setState(() => _simulationBanner = label);
    _bannerTimer?.cancel();
    _bannerTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        setState(() => _simulationBanner = null);
      }
    });
  }

  void _triggerOutcome(final String label, {required final double slideOutDx}) {
    _springAnim = Tween<double>(begin: _dragOffset, end: slideOutDx).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0.0).then((final _) {
      if (!mounted) {
        return;
      }
      setState(() {
        _simulationBanner = label;
        _dragOffset = 0.0;
      });
      _bannerTimer?.cancel();
      _bannerTimer = Timer(const Duration(milliseconds: 2200), () {
        if (mounted) {
          setState(() => _simulationBanner = null);
        }
      });
    });
  }

  void _springBack() {
    _springAnim = Tween<double>(begin: _dragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.elasticOut),
    );
    _animController.duration = const Duration(milliseconds: 550);
    _animController.forward(from: 0.0);
  }

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final caps = _swipeCapabilities;

    final progress = (_dragOffset.abs() / _threshold).clamp(0.0, 1.0);
    final isDraggingRight = _dragOffset > 0;
    final isDraggingLeft = _dragOffset < 0;
    final isAllowed = caps.isDismiss &&
        ((isDraggingRight && caps.allowRight) ||
            (isDraggingLeft && caps.allowLeft));
    final activeColor = !caps.isDismiss
        ? colorScheme.primary
        : isAllowed
            ? const Color(0xFF10B981) // Emerald
            : Colors.orangeAccent;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Interactive Gesture Surface
        MouseRegion(
          cursor: widget.queueSetup.dragBehaviorType == Disabled
              ? SystemMouseCursors.basic
              : (_isDragging
                  ? SystemMouseCursors.grabbing
                  : SystemMouseCursors.grab),
          child: GestureDetector(
            onHorizontalDragStart: _onHorizontalDragStart,
            onHorizontalDragUpdate: _onHorizontalDragUpdate,
            onHorizontalDragEnd: _onHorizontalDragEnd,
            child: Transform.translate(
              offset: Offset(_dragOffset, 0),
              child: Transform.rotate(
                angle: _dragOffset * 0.0003,
                child: _CardCanvas(
                  theme: widget.theme,
                  draft: widget.draft,
                  channelSetup: widget.channelSetup,
                  channel: widget.channel,
                ),
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // ── Gesture Feedback & Telemetry Bar ──
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: _isDragging
                  ? activeColor.withValues(alpha: 0.5)
                  : colorScheme.outlineVariant.withValues(alpha: 0.15),
            ),
          ),
          child: Column(
            children: [
              LayoutBuilder(
                builder: (final context, final constraints) {
                  final isCompact = constraints.maxWidth < 270;
                  final leftActive = isDraggingLeft && caps.isDismiss;
                  final rightActive = isDraggingRight && caps.isDismiss;
                  final leftColor = leftActive
                      ? (caps.allowLeft
                          ? const Color(0xFF10B981)
                          : Colors.orangeAccent)
                      : colorScheme.onSurface.withValues(
                          alpha: caps.allowLeft ? 0.5 : 0.3,
                        );
                  final rightColor = rightActive
                      ? (caps.allowRight
                          ? const Color(0xFF10B981)
                          : Colors.orangeAccent)
                      : colorScheme.onSurface.withValues(
                          alpha: caps.allowRight ? 0.5 : 0.3,
                        );

                  if (!caps.isDismiss) {
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          widget.queueSetup.dragBehaviorType == Disabled
                              ? Icons.block_rounded
                              : Icons.open_with_rounded,
                          size: 11,
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            _simulationBanner ?? 'DRAG: $_behaviorLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: _simulationBanner != null
                                  ? activeColor
                                  : colorScheme.onSurface
                                      .withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            caps.allowLeft
                                ? Icons.swipe_left_rounded
                                : Icons.block_rounded,
                            size: 11,
                            color: leftColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            caps.allowLeft
                                ? (isCompact ? '←' : '← DISMISS')
                                : '← LOCKED',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: leftActive
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: leftColor,
                            ),
                          ),
                        ],
                      ),
                      Flexible(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            _simulationBanner ??
                                (_isDragging
                                    ? '${(progress * 100).toInt()}% THRESHOLD'
                                    : (widget.draft.permanent
                                        ? 'LOCKED (PERMANENT)'
                                        : (caps.verticalHint ??
                                            (isCompact
                                                ? 'TEST SWIPE'
                                                : 'SWIPE TO DISMISS')))),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 9,
                              fontFamily: _isDragging ? 'monospace' : null,
                              fontWeight: FontWeight.w800,
                              color: _isDragging || _simulationBanner != null
                                  ? activeColor
                                  : colorScheme.onSurface
                                      .withValues(alpha: 0.4),
                            ),
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            caps.allowRight ? 'DISMISS →' : 'LOCKED →',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: rightActive
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: rightColor,
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            caps.allowRight
                                ? Icons.swipe_right_rounded
                                : Icons.block_rounded,
                            size: 11,
                            color: rightColor,
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 5),
              // Dynamic Fill Meter
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: SizedBox(
                  height: 3,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        color: colorScheme.onSurface.withValues(alpha: 0.08),
                      ),
                      if (isDraggingRight)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: progress,
                            child: Container(color: activeColor),
                          ),
                        )
                      else if (isDraggingLeft)
                        Align(
                          alignment: Alignment.centerRight,
                          child: FractionallySizedBox(
                            widthFactor: progress,
                            child: Container(color: activeColor),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Preview Card Canvas ─────────────────────────────────────────────────────

class _CardCanvas extends StatelessWidget {
  const _CardCanvas({
    required this.theme,
    required this.draft,
    required this.channelSetup,
    required this.channel,
  });

  final NotificationTheme theme;
  final NotificationDraft draft;
  final ChannelSetup channelSetup;
  final NotificationChannel channel;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final resolvedColor = theme.backgroundColor.withValues(
      alpha: theme.opacity.clamp(0.0, 1.0),
    );

    final cardContent = Padding(
      padding: theme.padding ??
          const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header: Icon + Title + Priority/Permanent Pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              IconTheme(
                data: theme.iconTheme ??
                    IconThemeData(
                      color: theme.foregroundColor,
                      size: 18,
                    ),
                child: channelSetup.iconPreset.toWidget() ??
                    channel.defaultIcon ??
                    Icon(
                      Icons.notifications_outlined,
                      size: 18,
                      color: theme.foregroundColor,
                    ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  draft.title.isEmpty ? 'Notification' : draft.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.titleTextStyle ??
                      TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: theme.foregroundColor,
                      ),
                ),
              ),
              if (draft.priority != null) ...[
                const SizedBox(width: 6),
                _PriorityBadge(priority: draft.priority!),
              ],
              if (draft.permanent) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: Colors.amber.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.lock_outline, size: 9, color: Colors.amber),
                      SizedBox(width: 3),
                      Text(
                        'PERMANENT',
                        style: TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),

          // Message Body
          Text(
            draft.message.isEmpty ? 'Message body...' : draft.message,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.messageTextStyle ??
                TextStyle(
                  fontSize: 12,
                  color: theme.foregroundColor.withValues(alpha: 0.82),
                  height: 1.35,
                ),
          ),

          // Action Buttons (draft override or inherited channel defaults)
          if (_hasFooterActions(
            draft.actionStyle,
            channelSetup.actionsPreset,
          )) ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: _buildPreviewActionChips(
                  draft: draft,
                  channelPreset: channelSetup.actionsPreset,
                  foregroundColor: theme.foregroundColor,
                ),
              ),
            ),
          ],

          // Auto-dismiss countdown bar indicator
          if (!draft.permanent && draft.dismissSeconds != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: 0.65,
                minHeight: 2.5,
                backgroundColor: theme.foregroundColor.withValues(alpha: 0.12),
                valueColor: AlwaysStoppedAnimation<Color>(
                  theme.foregroundColor.withValues(alpha: 0.45),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    // Apply Material & Optional Blur for Glassmorphism
    final isGlass = theme.opacity < 1.0;

    return Container(
      decoration: BoxDecoration(
        // Checker background to make glassmorphism instantly apparent
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [const Color(0xFF1E222D), const Color(0xFF151821)]
              : [const Color(0xFFE2E6EE), const Color(0xFFD6DBE4)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.2),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      alignment: Alignment.center,
      child: ClipPath(
        clipper: theme.shape != null ? _ShapeClipper(theme.shape!) : null,
        child: isGlass
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Material(
                  shape: theme.shape,
                  color: resolvedColor,
                  elevation: theme.elevation,
                  shadowColor: theme.shadowColor,
                  child: cardContent,
                ),
              )
            : Material(
                shape: theme.shape,
                color: resolvedColor,
                elevation: theme.elevation,
                shadowColor: theme.shadowColor,
                child: cardContent,
              ),
      ),
    );
  }
}

// ── Helpers ─────────────────────────────────────────────────────────────────

bool _hasFooterActions(
  final NotificationActionStyle style,
  final ChannelActionsPreset channelPreset,
) =>
    switch (style) {
      NotificationActionStyle.none =>
        channelPreset != ChannelActionsPreset.none,
      NotificationActionStyle.suppressed ||
      NotificationActionStyle.onTap =>
        false,
      NotificationActionStyle.button ||
      NotificationActionStyle.pin ||
      NotificationActionStyle.snooze ||
      NotificationActionStyle.snoozePresets ||
      NotificationActionStyle.reply ||
      NotificationActionStyle.multiAction =>
        true,
    };

List<Widget> _buildPreviewActionChips({
  required final NotificationDraft draft,
  required final ChannelActionsPreset channelPreset,
  required final Color foregroundColor,
}) {
  if (draft.actionStyle == NotificationActionStyle.none) {
    return switch (channelPreset) {
      ChannelActionsPreset.none => const [],
      ChannelActionsPreset.pin => [
          _PreviewActionChip(
            label: 'PIN',
            icon: Icons.push_pin_outlined,
            foregroundColor: foregroundColor,
          ),
        ],
      ChannelActionsPreset.snoozePresets => [
          _PreviewActionChip(
            label: 'SNOOZE',
            icon: Icons.snooze_rounded,
            foregroundColor: foregroundColor,
          ),
        ],
      ChannelActionsPreset.acknowledge => [
          _PreviewActionChip(
            label: 'OK',
            foregroundColor: foregroundColor,
          ),
        ],
      ChannelActionsPreset.reply => [
          _PreviewActionChip(
            label: 'REPLY',
            icon: Icons.reply_rounded,
            foregroundColor: foregroundColor,
          ),
        ],
    };
  }

  return [
    if (draft.actionStyle == NotificationActionStyle.button)
      _PreviewActionChip(
        label: draft.actionLabel.toUpperCase(),
        foregroundColor: foregroundColor,
        emphasis: draft.actionEmphasis,
      ),
    if (draft.actionStyle == NotificationActionStyle.reply ||
        draft.actionStyle == NotificationActionStyle.multiAction)
      _PreviewActionChip(
        label: 'REPLY',
        icon: Icons.reply_rounded,
        foregroundColor: foregroundColor,
      ),
    if (draft.actionStyle == NotificationActionStyle.snooze ||
        draft.actionStyle == NotificationActionStyle.snoozePresets ||
        draft.actionStyle == NotificationActionStyle.multiAction)
      _PreviewActionChip(
        label: 'SNOOZE',
        icon: Icons.snooze_rounded,
        foregroundColor: foregroundColor,
      ),
    if (draft.actionStyle == NotificationActionStyle.pin ||
        draft.actionStyle == NotificationActionStyle.multiAction)
      _PreviewActionChip(
        label: 'PIN',
        icon: Icons.push_pin_outlined,
        foregroundColor: foregroundColor,
      ),
  ];
}

class _ShapeClipper extends CustomClipper<Path> {
  const _ShapeClipper(this.shape);
  final ShapeBorder shape;

  @override
  Path getClip(final Size size) =>
      shape.getOuterPath(Rect.fromLTWH(0, 0, size.width, size.height));

  @override
  bool shouldReclip(covariant final _ShapeClipper oldClipper) =>
      oldClipper.shape != shape;
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(final BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            color: color,
            letterSpacing: 0.4,
          ),
        ),
      );
}

class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge({required this.priority});
  final NotificationPriority priority;

  @override
  Widget build(final BuildContext context) {
    final color = switch (priority) {
      NotificationPriority.low => Colors.blue,
      NotificationPriority.normal => Colors.green,
      NotificationPriority.high => Colors.orange,
      NotificationPriority.critical => Colors.redAccent,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        priority.name.toUpperCase(),
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }
}

class _PreviewActionChip extends StatelessWidget {
  const _PreviewActionChip({
    required this.label,
    required this.foregroundColor,
    this.icon,
    this.emphasis = NotificationActionEmphasis.standard,
  });

  final String label;
  final Color foregroundColor;
  final IconData? icon;
  final NotificationActionEmphasis emphasis;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final Color effectiveColor = switch (emphasis) {
      NotificationActionEmphasis.destructive => colorScheme.error,
      NotificationActionEmphasis.primary ||
      NotificationActionEmphasis.standard =>
        foregroundColor,
    };
    final double bgAlpha = switch (emphasis) {
      NotificationActionEmphasis.primary => 0.24,
      NotificationActionEmphasis.destructive => 0.16,
      NotificationActionEmphasis.standard => 0.15,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveColor.withValues(alpha: bgAlpha),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: effectiveColor.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: effectiveColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: emphasis == NotificationActionEmphasis.primary
                  ? FontWeight.w900
                  : FontWeight.w800,
              letterSpacing: 0.5,
              color: effectiveColor,
            ),
          ),
        ],
      ),
    );
  }
}
