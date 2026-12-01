// ignore_for_file: comment_references

import 'package:flutter/material.dart';
import 'package:meta/meta.dart';

import '../enums/enums.dart';
import '../notification/notification_action.dart';
import '../notification/theme/notification_theme_data.dart';

const infoColor = Color(0xFF51B4F9);
const warningColor = Color(0xFFC97725);
const errorColor = Color(0xFFD03332);
const successColor = Color(0xFF2D7512);

@immutable
class NotificationChannel {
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
  const NotificationChannel({
    required this.name,
    this.description,
    this.position,
    this.enabled = true,
    this.vibrate = true,
    this.theme,
    this.defaultColor,
    this.defaultForegroundColor,
    this.defaultBackgroundColor,
    this.defaultIcon,
    this.defaultDismissDuration,
    this.defaultPriority = NotificationPriority.normal,
    this.defaultActions = const [],
  });

  /// Channel Name
  final String name;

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

  /// A brief description of Channel Intention
  final String? description;

  /// Whether [NotificationWidget]s from this channel should be shown.
  ///
  /// When `false`, calls to [NotificationWidget.show] for notifications
  /// belonging to this channel are silently dropped by the coordinator.
  final bool enabled;

  /// Whether [NotificationWidget]s from this channel should trigger haptic
  /// feedback when they appear.
  ///
  /// > **Note**: Haptic feedback is currently driven at the gesture level
  /// > (on drag-start, slot-enter, and confirm). Per-channel vibration on
  /// > entry is planned. Setting this to `true` has no effect yet.
  @experimental
  final bool vibrate;

  /// [NotificationChannel]'s default [NotificationQueue].
  ///
  /// This binds the Channel [NotificationWidget]s to a [NotificationQueue]
  /// based on the [position].
  /// [NotificationQueue.position] position will override
  /// [NotificationChannel.position]
  /// if available.
  /// If null, binds to the system's default [NotificationQueue].
  final QueuePosition? position;

  /// Default duration of channel [NotificationWidget]s.
  ///
  /// [NotificationWidget.dismissDuration]s will override with
  /// [NotificationChannel.defaultDismissDuration]
  /// If set to null, channel [NotificationWidget]s will be permanent.
  final Duration? defaultDismissDuration;

  /// Default priority of channel notifications.
  final NotificationPriority defaultPriority;

  /// Theme tokens configuring the visual appearance of notifications routed
  /// through this channel.
  final NotificationThemeData? theme;

  /// Default notification color of the channel.
  ///
  /// Colors icon, borders and filled [QueueStyle]s' background color.
  /// [NotificationWidget]s can override with [NotificationWidget.color].
  /// Filled [QueueStyle]s will color notification body and foreground
  /// according to this.
  @Deprecated(
    'Use theme: NotificationThemeData(color: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? defaultColor;

  /// Default foreground color of channel notifications.
  ///
  /// Colors text, close, expand and action buttons and progressIndicator.
  /// [NotificationWidget]s can override with
  /// [NotificationWidget.foregroundColor].
  /// Filled [QueueStyle]s will ignore foreground color and color notification
  /// foreground using a high-contrast color to [defaultColor].
  @Deprecated(
    'Use theme: NotificationThemeData(foregroundColor: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? defaultForegroundColor;

  /// Default background color of [NotificationChannel]'s
  /// [NotificationWidget]s.
  ///
  /// Colors notification body.
  /// [NotificationWidget]s can override with
  /// [NotificationWidget.backgroundColor].
  /// Filled [QueueStyle]s will ignore background color and color notification
  /// body with [defaultColor].
  @Deprecated(
    'Use theme: NotificationThemeData(backgroundColor: ...) instead. '
    'Scheduled for removal in v0.6.0.',
  )
  final Color? defaultBackgroundColor;

  /// Default channel Icon
  final Widget? defaultIcon;

  /// Default actions inherited by notifications routed through this channel
  /// when they do not explicitly specify `actions`.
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
