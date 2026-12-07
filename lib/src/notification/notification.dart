import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:logd/logd.dart';
import 'package:meta/meta.dart';

import '../core/core.dart';
import '../enums/enums.dart';
import '../notification_channel/notification_channel.dart';
import '../notification_queue/notification_queue.dart';
import '../types/type_defs.dart';
import '../utils/utils.dart';
import 'interaction/widgets/widgets.dart';
import 'notification_action.dart';
import 'theme/theme.dart';

export 'interaction/drag_gesture_context.dart';
export 'interaction/drag_start_data.dart';
export 'interaction/gesture_state_machine.dart';
export 'interaction/overlays/overlays.dart';
export 'interaction/plugins/plugins.dart';
export 'interaction/widgets/widgets.dart';
export 'interaction/zones/zones.dart';
export 'notification_action.dart';
export 'theme/theme.dart';

part 'app_notification.dart';
part 'notification_card_actions.dart';
part 'notification_card_header.dart';
part 'notification_progress_bar.dart';
part 'notification_swipe_dismissible.dart';

/// A widget representing an individual notification card in a queue.
///
/// [NotificationWidget] encapsulates the content (title, message, icon),
/// visual style overrides (colors), behavior overrides (tap, drag), and
/// metadata (priority, groupKey) for a single notification.
///
/// To display a notification, construct a [NotificationWidget] and call [show]:
/// ```dart
/// NotificationWidget(
///   message: 'Successfully saved settings',
///   channelName: 'success',
/// ).show();
/// ```
@internal
@immutable
class NotificationWidget extends StatefulWidget
    implements NotificationThemeTarget {
  /// Creates a new [NotificationWidget] with the specified content and style
  /// overrides.
  ///
  /// The [message] is required and represents the main text of the
  /// notification.
  ///
  /// Use [channelName] to apply defaults from a registered
  /// [NotificationChannel].
  ///
  /// Override settings like [actions] (inheriting
  /// [NotificationChannel.defaultActions] when omitted), [tapBehavior],
  /// [dragBehavior], [dismissDuration], [contextMenuBuilder], [color],
  /// [backgroundColor], and [foregroundColor] to customize the card's
  /// appearance and behavior.
  ///
  /// Set [permanent] to true to prevent the card from auto-dismissing.
  factory NotificationWidget({
    required final String message,
    final String? id,
    final NotificationIdGenerator? idGenerator,
    final String channelName = 'default',
    final String? title,
    final QueuePosition? position,
    final List<NotificationAction>? actions,
    final TapBehavior? tapBehavior,
    final DragBehavior? dragBehavior,
    final LongPressDragBehavior? longPressDragBehavior,
    final Widget? icon,
    final Color? color,
    final Color? foregroundColor,
    final Color? backgroundColor,
    final Color? accentColor,
    final Duration? dismissDuration,
    final bool permanent = false,
    final NotificationPriority? priority,
    final bool initialIsPinned = false,
    final DateTime? snoozedAt,
    final String? groupKey,
    final ConfigurationManager? configuration,
    final QueueCoordinator? coordinator,
    final NotificationContextMenuBuilder? contextMenuBuilder,
  }) {
    assert(
      dismissDuration == null || dismissDuration > Duration.zero,
      'dismissDuration must be positive or null. '
      'Use permanent: true to keep a notification on screen indefinitely.',
    );
    final config = configuration ??
        coordinator?.configuration ??
        ConfigurationManager(
          queues: {const NotificationQueue()},
          channels: NotificationChannel.standardChannels(),
        );
    final resolvedId = id ??
        idGenerator?.nextId() ??
        coordinator?.idGenerator.nextId() ??
        config.idGenerator.nextId();
    final resolvedKey = GlobalObjectKey<NotificationWidgetState>(resolvedId);
    final resolveChannel = config.getChannel(channelName);
    final targetPosition = position ?? resolveChannel.position;
    final effectivePosition = config.getEffectiveQueuePosition(targetPosition);
    final resolvedQueue = config.getQueue(effectivePosition);

    // permanent: true forces null dismiss duration regardless of channel
    // default, allowing a single notification to opt out of auto-dismiss.
    final resolvedDismissDuration = permanent ? null : dismissDuration;
    final resolvedActions = actions ?? resolveChannel.defaultActions;

    return NotificationWidget._(
      id: resolvedId,
      key: resolvedKey,
      message: message,
      channelName: channelName,
      channel: resolveChannel,
      queue: resolvedQueue,
      title: title,
      actions: resolvedActions,
      tapBehavior: tapBehavior,
      dragBehavior: dragBehavior,
      longPressDragBehavior: longPressDragBehavior,
      icon: icon,
      color: color,
      foregroundColor: foregroundColor,
      backgroundColor: backgroundColor,
      accentColor: accentColor,
      dismissDuration: resolvedDismissDuration,
      permanent: permanent,
      priority: priority,
      initialIsPinned: initialIsPinned,
      snoozedAt: snoozedAt,
      groupKey: groupKey,
      coordinator: coordinator,
      contextMenuBuilder: contextMenuBuilder,
    );
  }
  NotificationWidget._({
    required final GlobalKey<NotificationWidgetState> key,
    required this.message,
    required this.id,
    required this.queue,
    required this.channelName,
    required this.channel,
    this.title,
    this.actions = const [],
    this.icon,
    this.color,
    this.foregroundColor,
    this.backgroundColor,
    this.accentColor,
    this.dismissDuration,
    this.permanent = false,
    this.tapBehavior,
    this.dragBehavior,
    this.longPressDragBehavior,
    this.priority,
    final bool initialIsPinned = false,
    final ValueNotifier<bool>? isPinnedNotifier,
    this.snoozedAt,
    final DateTime? createdAt,
    this.groupKey,
    this.coordinator,
    this.contextMenuBuilder,
  })  : _key = key,
        isPinnedNotifier =
            isPinnedNotifier ?? ValueNotifier<bool>(initialIsPinned),
        createdAt = createdAt ?? DateTime.now();

  /// Gets the effective [QueueCoordinator] for this notification.
  QueueCoordinator get effectiveCoordinator {
    if (coordinator != null) {
      return coordinator!;
    }
    throw StateError(
      'No QueueCoordinator bound to NotificationWidget ($id). '
      'Ensure a coordinator is passed or display notifications via '
      'NotificationController and NotificationScope.',
    );
  }

  final GlobalKey<NotificationWidgetState> _key;

  @override
  GlobalKey<NotificationWidgetState> get key => _key;

  /// ValueNotifier tracking the pinned status of this notification.
  final ValueNotifier<bool> isPinnedNotifier;

  /// Whether this notification is currently pinned.
  bool get isPinned => isPinnedNotifier.value;
  set isPinned(final bool value) => isPinnedNotifier.value = value;

  /// The timestamp when this notification was snoozed, if any.
  final DateTime? snoozedAt;

  /// The timestamp when this notification was created.
  final DateTime createdAt;

  /// Optional Notification ID
  ///
  /// A unique [GlobalKey] will be provided for [NotificationWidget]
  /// if [id] is provided or not,
  /// but to have more control over [NotificationWidget], you can
  /// set the [id] and use it.
  final String id;

  /// Name of the notification channel.
  ///
  /// Defaults to the system's default [NotificationChannel] if
  /// [channelName] is not registered.
  ///
  final String channelName;

  /// Optional group key for bundling notifications. If null, falls back to
  /// [channelName].
  final String? groupKey;

  /// The resolved group key, falling back to [channelName] if null.
  String get resolvedGroupKey => groupKey ?? channelName;

  /// Notification title
  final String? title;

  /// Notification message Text
  final String message;

  /// Footer actions attached to this notification.
  final List<NotificationAction> actions;

  /// Per-notification override for the tap behavior.
  ///
  /// When set, this takes precedence over the queue's
  /// [NotificationQueue.tapBehavior]. When null, the queue-level
  /// behavior is used.
  ///
  /// Example — make a single notification show a detail sheet on tap:
  /// ```dart
  /// NotificationWidget(
  ///   message: 'New message from Alice',
  ///   tapBehavior: TapToAct(
  ///     onTap: (n) => showDetailSheet(n),
  ///   ),
  /// )
  /// ```
  final TapBehavior? tapBehavior;

  /// Per-notification override for the drag behavior.
  final DragBehavior? dragBehavior;

  /// Per-notification override for the long-press drag behavior.
  final LongPressDragBehavior? longPressDragBehavior;

  /// Semantic priority rank override for this notification.
  ///
  /// When set, this takes precedence over the channel's default priority.
  final NotificationPriority? priority;

  /// The resolved priority level, falling back to channel default.
  NotificationPriority get resolvedPriority =>
      priority ?? channel.defaultPriority;

  /// Notification [Icon] widget
  ///
  /// An optional [Icon] widget shown besides the [message].
  final Widget? icon;

  /// Notification color.
  ///
  /// Colors notification icon, border, and body filled [QueueStyle]s.
  /// If null, defaults to Notification Channels
  /// [NotificationChannel.defaultColor] and if that's null
  /// [Theme.of(Context).colorScheme.primary].
  @Deprecated(
    'Use theme: NotificationThemeData(color: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? color;

  /// Notification foreground color.
  ///
  /// Colors notification texts, close, expand and action buttons
  /// and the progressIndicator.
  /// If null, defaults to Notification Channels
  /// [NotificationChannel.defaultForegroundColor] and if that's null
  /// [Theme.of(Context).colorScheme.onSurface].
  @Deprecated(
    'Use theme: NotificationThemeData(foregroundColor: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? foregroundColor;

  /// Notification background color
  ///
  /// Colors notification body.
  /// If null, defaults to Notification's
  /// [NotificationChannel.defaultBackgroundColor] and if that's not provided
  /// (null value or Unregistered [NotificationChannel]),
  /// [Theme.of(Context).colorScheme.surface].
  @Deprecated(
    'Use theme: NotificationThemeData(backgroundColor: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? backgroundColor;

  /// Optional experimental accent color override.
  @override
  @experimental
  final Color? accentColor;

  /// Notification dismiss duration.
  ///
  /// If `null`, defaults to [NotificationChannel.defaultDismissDuration]. If
  /// that is also null, or if the notification is pinned (`isPinned == true`),
  /// the notification remains permanent until explicitly dismissed.
  final Duration? dismissDuration;

  /// Whether this notification is permanent (immune to auto-dismiss timers).
  final bool permanent;

  final NotificationQueue queue;

  @override
  final NotificationChannel channel;

  /// The [QueueCoordinator] driving this notification instance.
  final QueueCoordinator? coordinator;

  /// Custom context menu builder for right-click and keyboard shortcut.
  final NotificationContextMenuBuilder? contextMenuBuilder;

  /// Converts this [NotificationWidget] back into an [AppNotification] intent.
  AppNotification toNotification() => AppNotification(
        id: id,
        title: title,
        message: message,
        channelName: channelName,
        priority: priority,
        tapBehavior: tapBehavior,
        groupKey: groupKey,
        icon: icon,
        accentColor: accentColor,
        dismissDuration: dismissDuration,
        permanent: permanent,
        actions: actions,
        contextMenuBuilder: contextMenuBuilder,
      );

  void show() => effectiveCoordinator.queue(this);

  Future<void> dismiss() async {
    final state = key.currentState;
    if (state != null) {
      await state.dismiss(reason: DismissReason.programmatic);
    } else {
      effectiveCoordinator.dismissWidget(
        this,
        reason: DismissReason.programmatic,
      );
    }
  }

  NotificationWidget? relocateTo(final QueuePosition position) =>
      effectiveCoordinator.relocateWidget(this, position);

  @override
  State<StatefulWidget> createState() => NotificationWidgetState();

  @override
  String toString({final DiagnosticLevel minLevel = DiagnosticLevel.info}) =>
      'NotificationWidget('
      'key: $key,'
      ' channel: $channelName,'
      ' title: $title,'
      ' message: $message,'
      ' actions: $actions,'
      ' icon: $icon,'
      ' backgroundColor: $backgroundColor,'
      ' color: $color,'
      ' dismissDuration: $dismissDuration,'
      ' tapBehavior: $tapBehavior,'
      ' dragBehavior: $dragBehavior,'
      ' longPressDragBehavior: $longPressDragBehavior,'
      ' priority: $priority)';

  NotificationWidget copyToQueue(
    final NotificationQueue targetQueue,
  ) =>
      NotificationWidget._(
        key: key,
        id: id,
        message: message,
        queue: targetQueue,
        channelName: channelName,
        channel: channel,
        title: title,
        actions: actions,
        tapBehavior: tapBehavior,
        dragBehavior: dragBehavior,
        longPressDragBehavior: longPressDragBehavior,
        icon: icon,
        color: color,
        foregroundColor: foregroundColor,
        backgroundColor: backgroundColor,
        accentColor: accentColor,
        dismissDuration: dismissDuration,
        permanent: permanent,
        priority: priority,
        isPinnedNotifier: isPinnedNotifier,
        snoozedAt: snoozedAt,
        createdAt: createdAt,
        groupKey: groupKey,
        coordinator: coordinator,
        contextMenuBuilder: contextMenuBuilder,
      );

  NotificationWidget copyForRequeue({
    final DateTime? snoozedAt,
  }) =>
      NotificationWidget._(
        key: key,
        id: id,
        message: message,
        queue: queue,
        channelName: channelName,
        channel: channel,
        title: title,
        actions: actions,
        tapBehavior: tapBehavior,
        dragBehavior: dragBehavior,
        longPressDragBehavior: longPressDragBehavior,
        icon: icon,
        color: color,
        foregroundColor: foregroundColor,
        backgroundColor: backgroundColor,
        accentColor: accentColor,
        dismissDuration: dismissDuration,
        permanent: permanent,
        priority: priority,
        isPinnedNotifier: isPinnedNotifier,
        snoozedAt: snoozedAt,
        createdAt: createdAt,
        groupKey: groupKey,
        coordinator: coordinator,
        contextMenuBuilder: contextMenuBuilder,
      );

  /// Creates a copy of this [NotificationWidget] with updated content and
  /// style fields for in-place mutation, preserving its runtime identity,
  /// creation timestamp, channel, and queue placement.
  NotificationWidget copyForUpdate({
    final String? message,
    final String? title,
    final Widget? icon,
    final List<NotificationAction>? actions,
    final NotificationPriority? priority,
    final Color? color,
    final Color? backgroundColor,
    final Color? foregroundColor,
    final Color? accentColor,
    final Duration? dismissDuration,
    final bool? permanent,
  }) {
    final effectivePermanent = permanent ?? this.permanent;
    final effectiveDuration =
        effectivePermanent ? null : (dismissDuration ?? this.dismissDuration);

    return NotificationWidget._(
      key: key,
      id: id,
      message: message ?? this.message,
      queue: queue,
      channelName: channelName,
      channel: channel,
      title: title ?? this.title,
      actions: actions ?? this.actions,
      tapBehavior: tapBehavior,
      dragBehavior: dragBehavior,
      longPressDragBehavior: longPressDragBehavior,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      foregroundColor: foregroundColor ?? this.foregroundColor,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      accentColor: accentColor ?? this.accentColor,
      dismissDuration: effectiveDuration,
      permanent: effectivePermanent,
      priority: priority ?? this.priority,
      isPinnedNotifier: isPinnedNotifier,
      snoozedAt: snoozedAt,
      createdAt: createdAt,
      groupKey: groupKey,
      coordinator: coordinator,
      contextMenuBuilder: contextMenuBuilder,
    );
  }

  /// Converts this [NotificationWidget] back into a lightweight
  /// [AppNotification] payload.
  AppNotification toAppNotification() => AppNotification(
        id: id,
        message: message,
        title: title,
        channelName: channelName,
        actions: actions,
        tapBehavior: tapBehavior,
        icon: icon,
        accentColor: accentColor,
        dismissDuration: dismissDuration,
        permanent: permanent,
        priority: priority,
        groupKey: groupKey,
        contextMenuBuilder: contextMenuBuilder,
      );
}

/// The active state of a [NotificationWidget].
///
/// This state manages the notification's lifecycle, gesture detection, timers,
/// and entrance/exit transitions.
@internal
class NotificationWidgetState extends State<NotificationWidget>
    with TickerProviderStateMixin, CoordinatorResolver<NotificationWidget> {
  late NotificationTheme theme;

  /// Caches the brightness last used to resolve the theme so that
  /// [didChangeDependencies] can skip re-resolving on every inherited
  /// widget change that does not affect colours (e.g. window resize).
  Brightness? _lastBrightness;

  Duration? get resolvedDismissDuration {
    if (widget.isPinned || widget.permanent) {
      return null;
    }
    return widget.dismissDuration ?? widget.channel.defaultDismissDuration;
  }

  bool get hasTitle => widget.title != null;

  bool get hasButtonAction => widget.actions.whereType<Button>().isNotEmpty;

  /// Resolves the effective tap behavior for this notification.
  ///
  /// The notification's own [NotificationWidget.tapBehavior] takes precedence
  /// over the queue-level [NotificationQueue.tapBehavior].
  TapBehavior get _resolvedTapBehavior {
    // 1. Per-notification override wins.
    if (widget.tapBehavior != null) {
      return widget.tapBehavior!;
    }
    // 2. Queue-level default.
    return widget.queue.tapBehavior;
  }

  LongPressDragBehavior get _resolvedLongPressDragBehavior =>
      widget.longPressDragBehavior ?? widget.queue.longPressDragBehavior;

  /// Whether user expanded the notification.
  ///
  /// An expanded notification will not be dismissed using [dismissTimer].
  final ValueNotifier<bool> isExpanded = ValueNotifier(false);
  final ValueNotifier<double> _showCloseButton = ValueNotifier(0.0);

  AnimationController? _dismissProgressController;
  final Set<TimerPauseReason> _pauseReasons = <TimerPauseReason>{};
  bool _hasWebHoverDisable = false;
  bool _hasWebMenuDisable = false;
  bool _hasBuiltOnce = false;
  bool _isDisposed = false;
  bool _isDismissing = false;
  QueueCoordinator? _cachedCoordinator;
  OverlayEntry? _contextMenuEntry;
  VoidCallback? _dismissContextMenu;
  TapDownDetails? _lastSecondaryTapDown;
  Offset? _lastTapDownPosition;
  PointerDeviceKind? _lastPointerDownKind;
  final GlobalKey<_NotificationCardActionsState> _actionsKey =
      GlobalKey<_NotificationCardActionsState>();
  static final Timer _dummyTimer = Timer(Duration.zero, () {});
  Timer? get dismissTimer =>
      _dismissProgressController != null ? _dummyTimer : null;

  /// Whether the auto-dismiss timer is currently paused by a drag gesture.
  @visibleForTesting
  bool get isDragPaused => _pauseReasons.contains(TimerPauseReason.drag);

  /// Whether the mouse cursor is currently hovering over this card.
  @visibleForTesting
  bool get isMouseHovering => _pauseReasons.contains(TimerPauseReason.hover);

  /// Whether the context menu is currently open.
  @visibleForTesting
  bool get isContextMenuOpen =>
      _pauseReasons.contains(TimerPauseReason.contextMenu);

  /// Whether Escape should stay scoped to a card-local modal/inline action
  /// (open inline Reply/Snooze picker or context menu) instead of dismissing.
  bool get shouldYieldEscape =>
      _pauseReasons.contains(TimerPauseReason.action) || isContextMenuOpen;

  /// The active set of pause reasons preventing the auto-dismiss timer.
  @visibleForTesting
  Set<TimerPauseReason> get pauseReasons => Set.unmodifiable(_pauseReasons);

  /// The progress controller driving the auto-dismiss timer, if active.
  @visibleForTesting
  AnimationController? get dismissProgressController =>
      _dismissProgressController;

  /// Whether this card is currently performing a dismissal animation.
  @visibleForTesting
  bool get isDismissing => _isDismissing;

  /// Whether the auto-dismiss timer should actively tick forward.
  bool get shouldTimerRun =>
      resolvedDismissDuration != null &&
      !widget.permanent &&
      !widget.isPinned &&
      _pauseReasons.isEmpty &&
      mounted &&
      !_isDisposed &&
      NotificationTimerScope.isEnabledNonSubscribing(context);

  void _syncTimerState() {
    if (!mounted || _isDisposed) {
      return;
    }
    if (_dismissProgressController == null) {
      if (shouldTimerRun) {
        initDismissTimer();
      }
      return;
    }
    if (shouldTimerRun) {
      if (!_dismissProgressController!.isAnimating &&
          _dismissProgressController!.status != AnimationStatus.completed) {
        _dismissProgressController!.forward();
      }
    } else {
      if (_dismissProgressController!.isAnimating) {
        _dismissProgressController!.stop(canceled: false);
      }
    }
  }

  void _setPauseReason(final TimerPauseReason reason, final bool active) {
    final changed =
        active ? _pauseReasons.add(reason) : _pauseReasons.remove(reason);
    if (changed) {
      _syncTimerState();
    }
  }

  late final AnimationController animationController;
  late final FocusNode _focusNode;

  /// Whether this notification card currently holds keyboard focus.
  bool get isFocused => _focusNode.hasFocus;

  /// Requests keyboard focus onto this notification card.
  void requestFocus() => _focusNode.requestFocus();

  /// Unfocuses keyboard focus from this notification card.
  void unfocus() {
    if (_focusNode.hasFocus) {
      _focusNode.unfocus();
    }
  }

  void _handleFocusChanged() {
    if (mounted) {
      if (widget.queue.closeButtonBehavior is! Hidden) {
        if (_focusNode.hasFocus) {
          _showCloseButton.value = 1.0;
        } else {
          _showCloseButton.value = widget.queue.closeButtonBehavior
              .onHover(isHovering: isMouseHovering);
        }
      }
      setState(() {});
    }
  }

  static final _logger = Logger.get('fnq.Notification');

  @override
  void initState() {
    _logger.debugBuffer
      ?..writeln('Created State.')
      ..sink();
    super.initState();
    _focusNode = FocusNode(debugLabel: 'NotificationCard_${widget.id}')
      ..addListener(_handleFocusChanged);
    _showCloseButton.value = widget.queue.closeButtonBehavior.initialOpacity;
    // NOTE: The entry/exit animation for this notification is driven by the
    // QueueWidget's item-level AnimationController (via
    // QueueWidget._buildItem).
    // This controller is intentionally NOT forwarded here to avoid a
    // redundant active ticker that would block pumpAndSettle() in tests.
    // It is kept as a TickerProvider placeholder and may be used for future
    // internal animations.
    animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
      animationBehavior: AnimationBehavior.preserve,
      reverseDuration: const Duration(milliseconds: 240),
    )..value = 1.0;

    widget.isPinnedNotifier.addListener(_handlePinChanged);
    if (widget.isPinned) {
      _pauseReasons.add(TimerPauseReason.pinned);
    }
    if (isExpanded.value) {
      _pauseReasons.add(TimerPauseReason.expanded);
    }
    if (widget.coordinator != null) {
      _cachedCoordinator = widget.coordinator;
    }
    if (NotificationTimerScope.isEnabledNonSubscribing(context)) {
      initDismissTimer();
      if (widget.channel.vibrate) {
        HapticFeedback.vibrate();
      }
    }
  }

  @override
  void didChangeDependencies() {
    _cachedCoordinator = resolveCoordinator(
      explicitCoordinator: widget.coordinator,
      callerName: 'NotificationWidget',
    );
    // Only re-resolve the theme when the platform brightness actually
    // changes. Skipping on every inherited-widget notification prevents
    // a full NotificationTheme reconstruction on each resize frame.
    final brightness = Theme.of(context).brightness;
    if (brightness != _lastBrightness) {
      _lastBrightness = brightness;
      theme = NotificationTheme.resolveWith(
        context,
        widget.queue.style,
        widget,
      );
    }

    NotificationTimerScope.isEnabled(context);
    _syncTimerState();

    _logger.debugBuffer
      ?..writeAll([
        'NotificationState: $this',
      ])
      ..sink();

    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(final NotificationWidget oldWidget) {
    _logger.debugBuffer
      ?..writeAll(['oldWidget: $oldWidget', 'newWidget: $widget'])
      ..sink();
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPinnedNotifier != widget.isPinnedNotifier) {
      oldWidget.isPinnedNotifier.removeListener(_handlePinChanged);
      widget.isPinnedNotifier.addListener(_handlePinChanged);
    }
    if (oldWidget.accentColor != widget.accentColor ||
        oldWidget.queue.style != widget.queue.style ||
        // ignore: deprecated_member_use_from_same_package
        oldWidget.color != widget.color ||
        // ignore: deprecated_member_use_from_same_package
        oldWidget.backgroundColor != widget.backgroundColor ||
        // ignore: deprecated_member_use_from_same_package
        oldWidget.foregroundColor != widget.foregroundColor) {
      theme = NotificationTheme.resolveWith(
        context,
        widget.queue.style,
        widget,
      );
    }
    if (oldWidget.permanent != widget.permanent ||
        oldWidget.dismissDuration != widget.dismissDuration) {
      if (widget.permanent || widget.isPinned) {
        ditchDismissTimer();
      } else if (resolvedDismissDuration != null) {
        if (_dismissProgressController == null) {
          initDismissTimer();
        } else {
          _dismissProgressController!.duration = resolvedDismissDuration;
        }
      }
    }
  }

  void _handlePinChanged() {
    if (widget.isPinned) {
      _setPauseReason(TimerPauseReason.pinned, true);
      ditchDismissTimer();
    } else {
      _setPauseReason(TimerPauseReason.pinned, false);
      initDismissTimer();
    }
    if (mounted) {
      setState(() {});
    }
  }

  QueueCoordinator get coordinator =>
      _cachedCoordinator ??
      resolveCoordinator(
        explicitCoordinator: widget.coordinator,
        callerName: 'NotificationWidget',
      );

  Future<void> dismiss({
    final DismissReason reason = DismissReason.programmatic,
  }) async {
    if (_isDismissing) {
      return;
    }
    _isDismissing = true;
    ditchDismissTimer();
    await animationController.reverse();
    coordinator.dismissWidget(widget, reason: reason);
    _logger.debugBuffer
      ?..writeAll(['Dismissed.'])
      ..sink();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _dismissContextMenu?.call();
    _dismissContextMenu = null;
    _contextMenuEntry?.remove();
    _contextMenuEntry = null;
    if (kIsWeb) {
      if (_hasWebHoverDisable) {
        _cachedCoordinator?.webContextMenuController.releaseDisable();
        _hasWebHoverDisable = false;
      }
      if (_hasWebMenuDisable) {
        _cachedCoordinator?.webContextMenuController.releaseDisable();
        _hasWebMenuDisable = false;
      }
    }
    _focusNode
      ..removeListener(_handleFocusChanged)
      ..dispose();
    widget.isPinnedNotifier.removeListener(_handlePinChanged);
    ditchDismissTimer();
    animationController.dispose();
    isExpanded.dispose();
    _showCloseButton.dispose();
    _logger.debugBuffer
      ?..writeln('Disposed')
      ..sink();

    super.dispose();
  }

  void initDismissTimer() {
    if (!shouldTimerRun) {
      return;
    }
    if (resolvedDismissDuration != null) {
      final wasNull = _dismissProgressController == null;
      if (wasNull) {
        _dismissProgressController = AnimationController(
          vsync: this,
          duration: resolvedDismissDuration,
        );
        _dismissProgressController!.addStatusListener((final status) {
          if (status == AnimationStatus.completed) {
            if (mounted && shouldTimerRun) {
              dismiss(reason: DismissReason.timeout);
            }
          }
        });
      } else {
        _dismissProgressController!.duration = resolvedDismissDuration;
      }
      _dismissProgressController!.reset();
      _dismissProgressController!.forward();
      if (wasNull && _hasBuiltOnce && mounted && !_isDisposed) {
        setState(() {});
      }
    }
  }

  void ditchDismissTimer() {
    final wasNotNull = _dismissProgressController != null;
    _dismissProgressController?.stop(canceled: false);
    _dismissProgressController?.dispose();
    _dismissProgressController = null;
    if (wasNotNull && _hasBuiltOnce && mounted && !_isDisposed) {
      setState(() {});
    }
  }

  /// Pauses the auto-dismiss timer (e.g. while being dragged or hovered).
  void pauseDismissTimer() {
    _setPauseReason(TimerPauseReason.drag, true);
  }

  /// Resumes the auto-dismiss timer if no other pause reasons are active.
  void resumeDismissTimer() {
    _setPauseReason(TimerPauseReason.drag, false);
  }

  void _toggleExpanded() {
    isExpanded.value = !isExpanded.value;
    _setPauseReason(TimerPauseReason.expanded, isExpanded.value);
    if (mounted) {
      setState(() {});
    }
  }

  KeyEventResult _handleCardKeyEvent(
    final FocusNode node,
    final KeyEvent event,
  ) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (_pauseReasons.contains(TimerPauseReason.action)) {
      return KeyEventResult.ignored;
    }

    if (isContextMenuOpen) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        _dismissContextMenu?.call();
        return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }

    final a11y = coordinator.configuration.a11yOptions;

    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final isControl = HardwareKeyboard.instance.isControlPressed;
    final isMeta = HardwareKeyboard.instance.isMetaPressed;
    final isAlt = HardwareKeyboard.instance.isAltPressed;
    final hasModifier = isControl || isMeta || isAlt;

    // Shift + Delete or Shift + Backspace dismisses the active bundle/group.
    if (a11y.enableKeyboardDismiss &&
        isShift &&
        !hasModifier &&
        (event.logicalKey == a11y.dismissKey ||
            event.logicalKey == LogicalKeyboardKey.backspace)) {
      coordinator.dismissGroup(
        widget.resolvedGroupKey,
        reason: DismissReason.programmatic,
      );
      return KeyEventResult.handled;
    }

    if (a11y.enableKeyboardDismiss && !hasModifier && !isShift) {
      if (event.logicalKey == a11y.dismissKey ||
          event.logicalKey == LogicalKeyboardKey.backspace) {
        dismiss(reason: DismissReason.programmatic);
        return KeyEventResult.handled;
      }

      if (a11y.escapeDismissesFocused &&
          event.logicalKey == LogicalKeyboardKey.escape) {
        dismiss(reason: DismissReason.programmatic);
        return KeyEventResult.handled;
      }
    } else if (!hasModifier &&
        !isShift &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _focusNode.unfocus();
      return KeyEventResult.handled;
    }

    // Toggle card expansion (E).
    if (!hasModifier &&
        !isShift &&
        event.logicalKey == LogicalKeyboardKey.keyE) {
      _toggleExpanded();
      return KeyEventResult.handled;
    }

    // Toggle pinned state (P).
    if (!hasModifier &&
        !isShift &&
        event.logicalKey == LogicalKeyboardKey.keyP) {
      _togglePin();
      return KeyEventResult.handled;
    }

    // Snooze notification (S).
    if (!hasModifier &&
        !isShift &&
        event.logicalKey == LogicalKeyboardKey.keyS) {
      final snooze = widget.actions.whereType<Snooze>().firstOrNull;
      if (snooze == null) {
        _snoozeFallback();
      } else if (snooze.presets.isNotEmpty) {
        _actionsKey.currentState?._enterInline(snooze);
      } else {
        _handleAction(snooze);
      }
      return KeyEventResult.handled;
    }

    // Context menu shortcut (Shift + F10 or ContextMenu key).
    if (a11y.enableContextMenu &&
        !hasModifier &&
        (event.logicalKey == LogicalKeyboardKey.contextMenu ||
            (isShift && event.logicalKey == LogicalKeyboardKey.f10))) {
      _openContextMenu(_cardGlobalCenter());
      return KeyEventResult.handled;
    }

    // Enter triggers the primary action if available, or card tap behavior.
    // Space is intentionally not handled here so it activates focused inner
    // elements (buttons, icons) when cycling through them via Tab.
    // Modifier combos (Ctrl+Enter, Cmd+Enter, Shift+Enter, Alt+Enter) are
    // app-level actions (e.g. Fire Draft) and MUST NOT be intercepted as
    // card taps!
    if (node.hasPrimaryFocus &&
        !hasModifier &&
        !isShift &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter)) {
      final primaryButton = widget.actions.whereType<Button>().firstOrNull;
      if (primaryButton != null) {
        _handleAction(primaryButton);
        return KeyEventResult.handled;
      }

      switch (_resolvedTapBehavior) {
        case TapDisabled():
          break;
        case TapToDismiss():
          coordinator.emitTapped(
            notification: widget,
            behavior: _resolvedTapBehavior,
          );
          dismiss(reason: DismissReason.userTap);
          return KeyEventResult.handled;
        case TapToExpand():
          coordinator.emitTapped(
            notification: widget,
            behavior: _resolvedTapBehavior,
          );
          _toggleExpanded();
          return KeyEventResult.handled;
        case TapToAct(:final onTap, :final dismissOnAct):
          coordinator.emitTapped(
            notification: widget,
            behavior: _resolvedTapBehavior,
          );
          onTap();
          if (dismissOnAct) {
            dismiss(reason: DismissReason.userTap);
          }
          return KeyEventResult.handled;
      }
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
        event.logicalKey == LogicalKeyboardKey.arrowRight) {
      final queueState =
          coordinator.getWidgetKey(widget.queue.position).currentState;
      queueState?.focusNext(widget.id);
      return KeyEventResult.handled;
    }

    if (event.logicalKey == LogicalKeyboardKey.arrowUp ||
        event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      final queueState =
          coordinator.getWidgetKey(widget.queue.position).currentState;
      queueState?.focusPrevious(widget.id);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  Future<void> _openContextMenu(final Offset globalPosition) async {
    final a11y = coordinator.configuration.a11yOptions;
    if (!a11y.enableContextMenu) {
      return;
    }

    _setPauseReason(TimerPauseReason.contextMenu, true);

    final position = RelativeRect.fromLTRB(
      globalPosition.dx,
      globalPosition.dy,
      globalPosition.dx,
      globalPosition.dy,
    );

    final List<PopupMenuEntry<void>> items;
    if (widget.contextMenuBuilder != null) {
      items = widget.contextMenuBuilder!(
        context,
        widget.toNotification(),
        coordinator.controller,
      );
    } else {
      items = _buildDefaultContextMenuItems();
    }

    if (kIsWeb && !_hasWebMenuDisable) {
      coordinator.webContextMenuController.requestDisable();
      _hasWebMenuDisable = true;
    }

    try {
      if (Navigator.maybeOf(context) != null) {
        final nav = Navigator.of(context);
        var isPopped = false;
        void dismissNavMenu() {
          if (!isPopped) {
            isPopped = true;
            if (nav.canPop()) {
              nav.pop();
            }
          }
        }

        coordinator.registerContextMenuDismiss(dismissNavMenu);
        try {
          await showMenu<void>(
            context: context,
            position: position,
            items: items,
            elevation: 6,
          );
        } finally {
          isPopped = true;
          coordinator.unregisterContextMenuDismiss(dismissNavMenu);
        }
      } else {
        await _openContextMenuViaOverlay(globalPosition, items);
      }
    } finally {
      _setPauseReason(TimerPauseReason.contextMenu, false);
      if (kIsWeb && _hasWebMenuDisable) {
        coordinator.webContextMenuController.releaseDisable();
        _hasWebMenuDisable = false;
      }
    }
  }

  Future<void> _openContextMenuViaOverlay(
    final Offset globalPosition,
    final List<PopupMenuEntry<void>> items,
  ) async {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) {
      return;
    }

    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final screenSize = overlayBox?.size ?? MediaQuery.sizeOf(context);

    const double menuMargin = 8.0;
    const double menuEstimatedWidth = 200.0;
    const double menuEstimatedHeight = 240.0;

    double left = globalPosition.dx;
    if (left + menuEstimatedWidth > screenSize.width - menuMargin) {
      left = screenSize.width - menuEstimatedWidth - menuMargin;
    }
    left = left.clamp(menuMargin, screenSize.width - menuMargin);

    double top = globalPosition.dy;
    if (top + menuEstimatedHeight > screenSize.height - menuMargin) {
      top = screenSize.height - menuEstimatedHeight - menuMargin;
    }
    top = top.clamp(menuMargin, screenSize.height - menuMargin);

    final completer = Completer<void>();
    OverlayEntry? entry;
    final menuKey = GlobalKey();
    var isRouteAdded = false;
    late final VoidCallback dismissOverlayMenu;
    late final PointerRoute onGlobalPointerEvent;

    onGlobalPointerEvent = (final event) {
      if (event is PointerDownEvent) {
        final renderBox =
            menuKey.currentContext?.findRenderObject() as RenderBox?;
        if (renderBox != null && renderBox.hasSize) {
          final local = renderBox.globalToLocal(event.position);
          if (!renderBox.paintBounds.contains(local)) {
            dismissOverlayMenu();
          }
        } else {
          dismissOverlayMenu();
        }
      }
    };

    dismissOverlayMenu = () {
      if (entry != null) {
        coordinator.unregisterContextMenuDismiss(dismissOverlayMenu);
        if (isRouteAdded) {
          isRouteAdded = false;
          GestureBinding.instance.pointerRouter
              .removeGlobalRoute(onGlobalPointerEvent);
        }
        entry!.remove();
        if (_contextMenuEntry == entry) {
          _contextMenuEntry = null;
        }
        entry = null;
        _dismissContextMenu = null;
        if (!completer.isCompleted) {
          completer.complete();
        }
      }
    };

    _dismissContextMenu = dismissOverlayMenu;
    coordinator.registerContextMenuDismiss(dismissOverlayMenu);
    isRouteAdded = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(onGlobalPointerEvent);

    entry = OverlayEntry(
      builder: (final _) => Theme(
        data: Theme.of(context),
        child: Directionality(
          textDirection: Directionality.of(context),
          child: Stack(
            children: [
              Positioned(
                left: left,
                top: top,
                child: CallbackShortcuts(
                  bindings: <ShortcutActivator, VoidCallback>{
                    const SingleActivator(LogicalKeyboardKey.escape):
                        dismissOverlayMenu,
                  },
                  child: Focus(
                    autofocus: true,
                    child: Semantics(
                      role: SemanticsRole.menu,
                      explicitChildNodes: true,
                      child: TapRegion(
                        key: menuKey,
                        consumeOutsideTaps: false,
                        onTapOutside: (final _) => dismissOverlayMenu(),
                        child: Material(
                          type: MaterialType.card,
                          elevation: 6,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: 160.0,
                              maxWidth: 280.0,
                            ),
                            child: IntrinsicWidth(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: items.map((final item) {
                                  if (item is PopupMenuItem) {
                                    return InkWell(
                                      onTap: item.enabled
                                          ? () {
                                              dismissOverlayMenu();
                                              item.onTap?.call();
                                            }
                                          : null,
                                      child: IgnorePointer(
                                        child: item,
                                      ),
                                    );
                                  }
                                  if (item is PopupMenuDivider) {
                                    return item;
                                  }
                                  return InkWell(
                                    onTap: dismissOverlayMenu,
                                    child: IgnorePointer(
                                      child: item,
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    _contextMenuEntry = entry;
    overlay.insert(entry!);
    await completer.future;
  }

  void _togglePin() {
    if (widget.isPinned) {
      coordinator.unpinById(widget.id);
    } else {
      coordinator.pinById(widget.id);
    }
    for (final pin in widget.actions.whereType<Pin>()) {
      pin.onPressed?.call();
    }
  }

  void _snoozeFallback() {
    final snoozeDuration = widget.dismissDuration ??
        widget.channel.defaultDismissDuration ??
        const Duration(seconds: 10);
    coordinator.snoozeById(widget.id, snoozeDuration);
  }

  Offset _cardGlobalCenter() {
    final renderBox = context.findRenderObject() as RenderBox?;
    return renderBox != null
        ? renderBox.localToGlobal(renderBox.size.center(Offset.zero))
        : Offset.zero;
  }

  Widget _menuActionIcon(final Widget? icon, final IconData fallback) {
    if (icon != null) {
      return IconTheme.merge(
        data: const IconThemeData(size: 18),
        child: icon,
      );
    }
    return Icon(fallback, size: 18);
  }

  List<
      ({
        String label,
        Widget? icon,
        IconData fallback,
        VoidCallback onTrigger
      })> _snoozeMenuEntries() {
    final snoozes = widget.actions.whereType<Snooze>();
    if (snoozes.isEmpty) {
      return [
        (
          label: 'Snooze',
          icon: null,
          fallback: Icons.snooze_rounded,
          onTrigger: _snoozeFallback,
        ),
      ];
    }

    final entries = <({
      String label,
      Widget? icon,
      IconData fallback,
      VoidCallback onTrigger,
    })>[];
    for (final snooze in snoozes) {
      final baseLabel = snooze.label ?? 'Snooze';
      if (snooze.presets.isEmpty) {
        entries.add(
          (
            label: baseLabel,
            icon: snooze.icon,
            fallback: Icons.snooze_rounded,
            onTrigger: () => _handleAction(snooze),
          ),
        );
      } else {
        for (final preset in snooze.presets) {
          final durationLabel =
              _NotificationCardActionsState._formatDuration(preset);
          entries.add(
            (
              label: '$baseLabel $durationLabel',
              icon: snooze.icon,
              fallback: Icons.snooze_rounded,
              onTrigger: () => _handleSnoozeDuration(snooze, preset),
            ),
          );
        }
      }
    }
    return entries;
  }

  List<
      ({
        String label,
        Widget? icon,
        IconData fallback,
        VoidCallback onTrigger
      })> _cardActionMenuEntries() {
    final entries = <({
      String label,
      Widget? icon,
      IconData fallback,
      VoidCallback onTrigger,
    })>[];
    for (final action in widget.actions) {
      switch (action) {
        case Button():
          entries.add(
            (
              label: action.label,
              icon: action.icon,
              fallback: Icons.touch_app_rounded,
              onTrigger: () => _handleAction(action),
            ),
          );
        case Reply():
          entries.add(
            (
              label: action.label,
              icon: action.icon,
              fallback: Icons.reply_rounded,
              onTrigger: () => _actionsKey.currentState?._enterInline(action),
            ),
          );
        case Pin():
        case Snooze():
          break;
      }
    }
    return entries;
  }

  PopupMenuItem<void> _buildActionMenuItem(
    final ({
      String label,
      Widget? icon,
      IconData fallback,
      VoidCallback onTrigger,
    }) entry,
  ) =>
      PopupMenuItem<void>(
        onTap: entry.onTrigger,
        child: Row(
          children: [
            _menuActionIcon(entry.icon, entry.fallback),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );

  ({String label, Widget? icon, IconData fallback, VoidCallback onTrigger})
      _pinMenuEntry() {
    final pin = widget.actions.whereType<Pin>().firstOrNull;
    return (
      label: widget.isPinned
          ? (pin?.unpinLabel ?? 'Unpin')
          : (pin?.label ?? 'Pin'),
      icon: pin?.icon,
      fallback:
          widget.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
      onTrigger: _togglePin,
    );
  }

  List<PopupMenuEntry<void>> _buildDefaultContextMenuItems() => [
        _buildActionMenuItem(_pinMenuEntry()),
        for (final entry in _snoozeMenuEntries()) _buildActionMenuItem(entry),
        _buildActionMenuItem(
          (
            label: 'Copy Message',
            icon: null,
            fallback: Icons.copy_rounded,
            onTrigger: () {
              Clipboard.setData(ClipboardData(text: widget.message));
            },
          ),
        ),
        for (final entry in _cardActionMenuEntries())
          _buildActionMenuItem(entry),
        _buildActionMenuItem(
          (
            label: 'Dismiss',
            icon: null,
            fallback: Icons.close_rounded,
            onTrigger: () {
              dismiss(reason: DismissReason.userTap);
            },
          ),
        ),
      ];

  @override
  // The transition animation is already applied by QueueWidget._buildItem using
  // the queue-level item AnimationController. Applying it again here would
  // create a double-transition and an extra active ticker that hangs tests.
  Widget build(final BuildContext context) {
    _hasBuiltOnce = true;

    final title = widget.title;
    final message = widget.message;
    final semanticLabel = title != null && title.isNotEmpty
        ? 'Notification: $title, $message'
        : 'Notification: $message';
    final pinEntry = _pinMenuEntry();

    return Semantics(
      container: true,
      focused: _focusNode.hasFocus,
      label: semanticLabel,
      hint: 'Press Delete or Escape to dismiss. '
          'Press Enter to act, E to expand, P to pin, '
          'or Tab to reach action buttons.',
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Dismiss'): () {
          dismiss(reason: DismissReason.programmatic);
        },
        CustomSemanticsAction(
          label: isExpanded.value ? 'Collapse' : 'Expand',
        ): _toggleExpanded,
        CustomSemanticsAction(label: pinEntry.label): pinEntry.onTrigger,
        for (final entry in _snoozeMenuEntries())
          CustomSemanticsAction(label: entry.label): entry.onTrigger,
        for (final entry in _cardActionMenuEntries())
          CustomSemanticsAction(label: entry.label): entry.onTrigger,
      },
      child: Focus(
        focusNode: _focusNode,
        onKeyEvent: _handleCardKeyEvent,
        child: _buildNotification(),
      ),
    );
  }

  Widget _buildNotification() => Directionality(
        textDirection: Utils.estimateDirectionOfText(
          widget.title ?? widget.message,
        ),
        child: ValueListenableBuilder(
          valueListenable: isExpanded,
          builder: (final context, final isExpanded, final child) {
            final useBlur = theme.opacity < 1.0;
            final isFocused = _focusNode.hasFocus;
            final ShapeBorder? effectiveShape;
            if (isFocused) {
              final focusColor = theme.color != Colors.transparent
                  ? theme.color
                  : Theme.of(context).colorScheme.primary;
              final baseShape = theme.shape;
              if (baseShape is RoundedRectangleBorder) {
                effectiveShape = baseShape.copyWith(
                  side: BorderSide(
                    color: focusColor,
                    width: 2.5,
                  ),
                );
              } else {
                effectiveShape = RoundedRectangleBorder(
                  borderRadius: theme.borderRadius,
                  side: BorderSide(
                    color: focusColor,
                    width: 2.5,
                  ),
                );
              }
            } else {
              effectiveShape = theme.shape;
            }

            final content = Material(
              shape: effectiveShape,
              borderOnForeground: true,
              type: MaterialType.canvas,
              color: theme.backgroundColor.withValues(alpha: theme.opacity),
              child: Listener(
                onPointerDown: (final event) {
                  _lastPointerDownKind = event.kind;
                  _setPauseReason(TimerPauseReason.touchHold, true);
                },
                onPointerUp: (final _) {
                  _setPauseReason(TimerPauseReason.touchHold, false);
                },
                child: MouseRegion(
                  onEnter: (final _) {
                    if (kIsWeb &&
                        coordinator
                            .configuration.a11yOptions.enableContextMenu) {
                      if (!_hasWebHoverDisable) {
                        coordinator.webContextMenuController.requestDisable();
                        _hasWebHoverDisable = true;
                      }
                    }
                    _showCloseButton.value = widget.queue.closeButtonBehavior
                        .onHover(isHovering: true);
                    _setPauseReason(TimerPauseReason.hover, true);
                  },
                  onExit: (final _) {
                    if (kIsWeb && _hasWebHoverDisable) {
                      coordinator.webContextMenuController.releaseDisable();
                      _hasWebHoverDisable = false;
                    }
                    _showCloseButton.value = widget.queue.closeButtonBehavior
                        .onHover(isHovering: false);
                    _setPauseReason(TimerPauseReason.hover, false);
                  },
                  child: InkWell(
                    canRequestFocus: false,
                    onTapDown: (final details) {
                      _focusNode.requestFocus();
                      _lastTapDownPosition = details.globalPosition;
                    },
                    onSecondaryTapDown: (final details) {
                      _focusNode.requestFocus();
                      _lastSecondaryTapDown = details;
                    },
                    onSecondaryTap: () {
                      if (_lastSecondaryTapDown != null) {
                        _openContextMenu(_lastSecondaryTapDown!.globalPosition);
                      }
                    },
                    onLongPress: _resolvedLongPressDragBehavior is Disabled &&
                            (_cachedCoordinator?.configuration.a11yOptions
                                    .enableContextMenu ??
                                true)
                        ? () {
                            if (_lastPointerDownKind ==
                                PointerDeviceKind.mouse) {
                              return;
                            }
                            _openContextMenu(
                              _lastTapDownPosition ?? _cardGlobalCenter(),
                            );
                          }
                        : null,
                    onTap: switch (_resolvedTapBehavior) {
                      TapDisabled() =>
                        () {}, // Intercept tap to prevent drag FSM reset
                      TapToDismiss() => () {
                          coordinator.emitTapped(
                            notification: widget,
                            behavior: _resolvedTapBehavior,
                          );
                          dismiss(reason: DismissReason.userTap);
                        },
                      TapToExpand() => () {
                          coordinator.emitTapped(
                            notification: widget,
                            behavior: _resolvedTapBehavior,
                          );
                          _toggleExpanded();
                        },
                      TapToAct(:final onTap, :final dismissOnAct) => () {
                          coordinator.emitTapped(
                            notification: widget,
                            behavior: _resolvedTapBehavior,
                          );
                          onTap();
                          if (dismissOnAct) {
                            dismiss(reason: DismissReason.userTap);
                          }
                        },
                    },
                    child: ConstrainedBox(
                      // NOTE: Using a plain ConstrainedBox (not
                      // AnimatedContainer) because the constraints only
                      // change during window resize. Running dozens of
                      // 220 ms animations concurrently during resize was
                      // the primary cause of CPU spikes and crashes.
                      constraints: Utils.horizontalConstraints(
                        context,
                        widget.queue.maxWidth,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: theme.border,
                        ),
                        child: Padding(
                          padding: theme.padding ??
                              EdgeInsetsDirectional.symmetric(
                                vertical: isExpanded ? 8 : 4,
                                horizontal: 4,
                              ),
                          child: Column(
                            spacing: 4,
                            children: [
                              NotificationCardHeader(
                                title: widget.title,
                                isExpanded: isExpanded,
                                verticalDirection:
                                    widget.queue.verticalDirection,
                                foregroundColor: theme.foregroundColor,
                                onToggleExpanded: _toggleExpanded,
                                onDismiss: dismiss,
                                closeButtonOpacity: _showCloseButton,
                                titleTextStyle: theme.titleTextStyle,
                                hasTitle: hasTitle,
                              ),
                              Padding(
                                padding: const EdgeInsetsGeometry.symmetric(
                                  horizontal: 12,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 8,
                                  children: [
                                    IconTheme(
                                      data: theme.iconTheme ??
                                          IconThemeData(
                                            color: theme.color,
                                            size: 24,
                                          ),
                                      child: widget.icon ??
                                          widget.channel.defaultIcon ??
                                          const SizedBox.shrink(),
                                    ),
                                    Expanded(
                                      child: Text(
                                        widget.message,
                                        style: theme.messageTextStyle ??
                                            theme.themeData.textTheme.bodyMedium
                                                ?.copyWith(
                                              color: theme.foregroundColor,
                                            ),
                                        maxLines: isExpanded ? 10 : 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              NotificationCardActions(
                                key: _actionsKey,
                                actions: widget.actions,
                                isPinned: widget.isPinned,
                                foregroundColor: theme.foregroundColor,
                                onAction: _handleAction,
                                onSnoozeDuration: _handleSnoozeDuration,
                                onReplySubmitted: _handleReplySubmitted,
                                onInlineActiveChanged: ({
                                  required final active,
                                }) =>
                                    _setPauseReason(
                                  TimerPauseReason.action,
                                  active,
                                ),
                                onRestoreCardFocus: _focusNode.requestFocus,
                                actionTextStyle: theme.actionTextStyle,
                              ),
                              NotificationProgressBar(
                                animation: _dismissProgressController,
                                foregroundColor: theme.foregroundColor,
                                backgroundColor: theme.backgroundColor,
                                isExpanded: isExpanded,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );

            // Conditionally omit BackdropFilter entirely when opacity == 1.0.
            // Even `enabled: false` installs a compositing layer and can
            // schedule continuous frames in the test environment, permanently
            // blocking pumpAndSettle().
            return ClipRRect(
              borderRadius: theme.borderRadius,
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOutCubic,
                child: useBlur
                    ? BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
                        child: content,
                      )
                    : content,
              ),
            );
          },
        ),
      );

  void _handleAction(final NotificationAction action) {
    switch (action) {
      case Button(:final onPressed, :final dismissOnPressed):
        onPressed();
        if (dismissOnPressed) {
          dismiss(reason: DismissReason.userTap);
        }
      case Pin(:final onPressed):
        if (widget.isPinned) {
          coordinator.unpinWidget(widget);
        } else {
          coordinator.pinWidget(widget);
        }
        onPressed?.call();
      case Snooze(:final duration, :final onSnoozed):
        final effectiveDuration = duration ??
            widget.dismissDuration ??
            widget.channel.defaultDismissDuration ??
            const Duration(seconds: 10);
        coordinator.snoozeWidget(widget, effectiveDuration);
        onSnoozed?.call(effectiveDuration);
      case Reply():
        // Handled via inline composer in NotificationCardActions.
        break;
    }
  }

  void _handleSnoozeDuration(final Snooze action, final Duration duration) {
    coordinator.snoozeWidget(widget, duration);
    action.onSnoozed?.call(duration);
  }

  void _handleReplySubmitted(final Reply action, final String text) {
    action.onSubmitted(text);
    if (action.dismissOnSubmit) {
      dismiss(reason: DismissReason.userTap);
    }
  }
}

/// Scope widget controlling whether dismiss timers are allowed to run for
/// descendant [NotificationWidget]s.
///
/// When [enabled] is false (e.g. for peek cards underneath lifted group
/// representatives or paused bundles), descendant notifications ditch their
/// dismiss timers and remain in a dormant state.
@internal
class NotificationTimerScope extends InheritedWidget {
  const NotificationTimerScope({
    required this.enabled,
    required super.child,
    super.key,
  });

  final bool enabled;

  static bool isEnabled(final BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NotificationTimerScope>()
          ?.enabled ??
      true;

  static bool isEnabledNonSubscribing(final BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<NotificationTimerScope>()
          ?.enabled ??
      true;

  @override
  bool updateShouldNotify(covariant final NotificationTimerScope oldWidget) =>
      enabled != oldWidget.enabled;
}
