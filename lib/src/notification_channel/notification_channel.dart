// ignore_for_file: comment_references

import 'package:flutter/material.dart';

import '../enums/enums.dart';
import '../notification/notification_action.dart';
import '../notification/theme/notification_theme_data.dart';

const infoColor = Color(0xFF51B4F9);
const warningColor = Color(0xFFC97725);
const errorColor = Color(0xFFD03332);
const successColor = Color(0xFF2D7512);

/// Defines channel-level defaults, routing, and theme configuration for
/// notifications matching [name].
@immutable
class NotificationChannel {
  /// Creates the built-in `'default'` fallback channel.
  factory NotificationChannel.defaultChannel({
    final String? description = 'Default notification channel.',
    final QueuePosition? position,
    final Duration? defaultDismissDuration,
    final Color? defaultColor,
    final Color? defaultBackgroundColor,
    final Color? defaultForegroundColor,
    final Widget? defaultIcon,
    final bool enabled = true,
    final bool vibrate = false,
    final NotificationPriority defaultPriority = NotificationPriority.normal,
    final NotificationThemeData? theme,
    final List<NotificationAction> defaultActions = const [],
  }) =>
      NotificationChannel(
        name: 'default',
        description: description,
        defaultColor: defaultColor,
        defaultDismissDuration: defaultDismissDuration,
        defaultBackgroundColor: defaultBackgroundColor,
        enabled: enabled,
        defaultForegroundColor: defaultForegroundColor,
        defaultIcon: defaultIcon,
        position: position,
        vibrate: vibrate,
        defaultPriority: defaultPriority,
        theme: theme,
        defaultActions: defaultActions,
      );

  /// Creates the built-in `'success'` channel with an optimistic accent
  /// color and check icon.
  factory NotificationChannel.successChannel({
    final String? description = 'Success notification channel.',
    final QueuePosition? position,
    final Duration? defaultDismissDuration = const Duration(seconds: 5),
    final Color? defaultColor = successColor,
    final Color? defaultBackgroundColor,
    final Color? defaultForegroundColor,
    final Widget? defaultIcon = const Icon(Icons.check_circle),
    final bool enabled = true,
    final bool vibrate = false,
    final NotificationPriority defaultPriority = NotificationPriority.normal,
    final NotificationThemeData? theme,
    final List<NotificationAction> defaultActions = const [],
  }) =>
      NotificationChannel(
        name: 'success',
        description: description,
        position: position,
        defaultDismissDuration: defaultDismissDuration,
        defaultColor: defaultColor,
        defaultBackgroundColor: defaultBackgroundColor,
        defaultForegroundColor: defaultForegroundColor,
        defaultIcon: defaultIcon,
        enabled: enabled,
        vibrate: vibrate,
        defaultPriority: defaultPriority,
        theme: theme,
        defaultActions: defaultActions,
      );

  /// Creates the built-in `'info'` channel with low default priority and an
  /// info icon.
  factory NotificationChannel.infoChannel({
    final String? description = 'Info notification channel.',
    final QueuePosition? position,
    final Duration? defaultDismissDuration = const Duration(seconds: 5),
    final Color? defaultColor = infoColor,
    final Color? defaultBackgroundColor,
    final Color? defaultForegroundColor,
    final Widget? defaultIcon = const Icon(Icons.info),
    final bool enabled = true,
    final bool vibrate = false,
    final NotificationPriority defaultPriority = NotificationPriority.low,
    final NotificationThemeData? theme,
    final List<NotificationAction> defaultActions = const [],
  }) =>
      NotificationChannel(
        name: 'info',
        description: description,
        position: position,
        defaultDismissDuration: defaultDismissDuration,
        defaultColor: defaultColor,
        defaultBackgroundColor: defaultBackgroundColor,
        defaultForegroundColor: defaultForegroundColor,
        defaultIcon: defaultIcon,
        enabled: enabled,
        vibrate: vibrate,
        defaultPriority: defaultPriority,
        theme: theme,
        defaultActions: defaultActions,
      );

  /// Creates the built-in `'error'` channel with high default priority and
  /// an error icon.
  factory NotificationChannel.errorChannel({
    final String? description = 'Error notification channel.',
    final QueuePosition? position,
    final Duration? defaultDismissDuration = const Duration(seconds: 5),
    final Color? defaultColor = errorColor,
    final Color? defaultBackgroundColor,
    final Color? defaultForegroundColor,
    final Widget? defaultIcon = const Icon(Icons.error),
    final bool enabled = true,
    final bool vibrate = false,
    final NotificationPriority defaultPriority = NotificationPriority.high,
    final NotificationThemeData? theme,
    final List<NotificationAction> defaultActions = const [],
  }) =>
      NotificationChannel(
        name: 'error',
        description: description,
        position: position,
        defaultDismissDuration: defaultDismissDuration,
        defaultColor: defaultColor,
        defaultBackgroundColor: defaultBackgroundColor,
        defaultForegroundColor: defaultForegroundColor,
        defaultIcon: defaultIcon,
        enabled: enabled,
        vibrate: vibrate,
        defaultPriority: defaultPriority,
        theme: theme,
        defaultActions: defaultActions,
      );

  /// Creates the built-in `'warning'` channel with an amber accent and
  /// warning icon.
  factory NotificationChannel.warningChannel({
    final String? description = 'Warning notification channel.',
    final QueuePosition? position,
    final Duration? defaultDismissDuration = const Duration(seconds: 5),
    final Color? defaultColor = warningColor,
    final Color? defaultBackgroundColor,
    final Color? defaultForegroundColor,
    final Widget? defaultIcon = const Icon(Icons.warning),
    final bool enabled = true,
    final bool vibrate = false,
    final NotificationPriority defaultPriority = NotificationPriority.normal,
    final NotificationThemeData? theme,
    final List<NotificationAction> defaultActions = const [],
  }) =>
      NotificationChannel(
        name: 'warning',
        description: description,
        position: position,
        defaultDismissDuration: defaultDismissDuration,
        defaultColor: defaultColor,
        defaultBackgroundColor: defaultBackgroundColor,
        defaultForegroundColor: defaultForegroundColor,
        defaultIcon: defaultIcon,
        enabled: enabled,
        vibrate: vibrate,
        defaultPriority: defaultPriority,
        theme: theme,
        defaultActions: defaultActions,
      );

  /// Creates a notification channel named [name] with optional routing,
  /// appearance, and action defaults.
  const NotificationChannel({
    required this.name,
    this.description,
    this.position,
    this.enabled = true,
    this.vibrate = false,
    this.theme,
    this.defaultColor,
    this.defaultForegroundColor,
    this.defaultBackgroundColor,
    this.defaultIcon,
    this.defaultDismissDuration,
    this.defaultPriority = NotificationPriority.normal,
    this.defaultActions = const [],
  });

  /// Unique channel identifier string (e.g. `'info'`, `'orders'`).
  final String name;

  /// Returns the built-in `'success'`, `'info'`, `'error'`, and `'warning'`
  /// channels configured with shared defaults.
  static Set<NotificationChannel> standardChannels({
    final QueuePosition? position,
    final Duration? defaultDismissDuration = const Duration(seconds: 5),
    final bool enabled = true,
    final bool vibrate = false,
  }) =>
      {
        NotificationChannel.successChannel(
          position: position,
          defaultDismissDuration: defaultDismissDuration,
          enabled: enabled,
          vibrate: vibrate,
        ),
        NotificationChannel.infoChannel(
          position: position,
          defaultDismissDuration: defaultDismissDuration,
          enabled: enabled,
          vibrate: vibrate,
        ),
        NotificationChannel.errorChannel(
          position: position,
          defaultDismissDuration: defaultDismissDuration,
          enabled: enabled,
          vibrate: vibrate,
        ),
        NotificationChannel.warningChannel(
          position: position,
          defaultDismissDuration: defaultDismissDuration,
          enabled: enabled,
          vibrate: vibrate,
        ),
      };

  /// Human-readable summary describing the domain intent of this channel.
  final String? description;

  /// Whether notifications from this channel should be shown.
  ///
  /// When `false`, calls to [NotificationController.show] for notifications
  /// belonging to this channel are silently dropped by the coordinator.
  final bool enabled;

  /// Whether notifications on this channel trigger device haptic feedback
  /// (`HapticFeedback.vibrate()`) when first presented on screen.
  ///
  /// Defaults to `false` across all constructors and built-in channels.
  final bool vibrate;

  /// Default [NotificationQueue] position for notifications on this channel.
  ///
  /// Binds channel notifications to a [NotificationQueue] based on
  /// [position], unless overridden by `targetPosition` on dispatch.
  /// If `null`, binds to the system's default [NotificationQueue].
  final QueuePosition? position;

  /// Default dismiss duration of notifications on this channel.
  ///
  /// Overridden when [AppNotification.dismissDuration] is non-null. If `null`
  /// on both, notifications remain permanent until dismissed.
  final Duration? defaultDismissDuration;

  /// Default priority of channel notifications.
  final NotificationPriority defaultPriority;

  /// Theme tokens configuring the visual appearance of notifications routed
  /// through this channel.
  final NotificationThemeData? theme;

  /// Default notification color of the channel.
  ///
  /// Colors icon, borders, and filled [QueueStyle] backgrounds.
  /// Filled [QueueStyle]s derive body and high-contrast foreground colors from
  /// this token unless overridden via [AppNotification.accentColor].
  @Deprecated(
    'Use theme: NotificationThemeData(color: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? defaultColor;

  /// Default foreground color of channel notifications.
  ///
  /// Colors text, close, expand, action buttons, and the progress indicator.
  /// Filled [QueueStyle]s derive foreground contrast from [defaultColor].
  @Deprecated(
    'Use theme: NotificationThemeData(foregroundColor: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? defaultForegroundColor;

  /// Default background color of notifications on this channel.
  ///
  /// Colors the notification card body when not using [FilledQueueStyle].
  @Deprecated(
    'Use theme: NotificationThemeData(backgroundColor: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? defaultBackgroundColor;

  /// Default leading icon widget for notifications on this channel.
  final Widget? defaultIcon;

  /// Default actions inherited by notifications routed through this channel
  /// when [AppNotification.actions] is `null`.
  ///
  /// Notifications can pass `const []` to suppress channel defaults. Avoid
  /// attaching shared `FocusNode` instances to channel-wide defaults if
  /// multiple notifications on this channel can display concurrently.
  final List<NotificationAction> defaultActions;

  /// Creates a copy of this [NotificationChannel] with the given fields
  /// replaced.
  NotificationChannel copyWith({
    final String? name,
    final String? description,
    final QueuePosition? position,
    final bool? enabled,
    final bool? vibrate,
    final NotificationThemeData? theme,
    final Color? defaultColor,
    final Color? defaultForegroundColor,
    final Color? defaultBackgroundColor,
    final Widget? defaultIcon,
    final Duration? defaultDismissDuration,
    final NotificationPriority? defaultPriority,
    final List<NotificationAction>? defaultActions,
  }) =>
      NotificationChannel(
        name: name ?? this.name,
        description: description ?? this.description,
        position: position ?? this.position,
        enabled: enabled ?? this.enabled,
        vibrate: vibrate ?? this.vibrate,
        theme: theme ?? this.theme,
        defaultColor: defaultColor ?? this.defaultColor,
        defaultForegroundColor:
            defaultForegroundColor ?? this.defaultForegroundColor,
        defaultBackgroundColor:
            defaultBackgroundColor ?? this.defaultBackgroundColor,
        defaultIcon: defaultIcon ?? this.defaultIcon,
        defaultDismissDuration:
            defaultDismissDuration ?? this.defaultDismissDuration,
        defaultPriority: defaultPriority ?? this.defaultPriority,
        defaultActions: defaultActions ?? this.defaultActions,
      );

  @override
  String toString() =>
      'NotificationChannel{name: $name, priority: $defaultPriority'
      '${description != null ? ', description: $description,\n' : ''}}';
}
