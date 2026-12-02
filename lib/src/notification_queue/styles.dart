part of 'notification_queue.dart';

/// Physical chassis and container geometry applied to notification cards inside
/// a [NotificationQueue].
///
/// [QueueStyle] governs how each card is shaped and framed (`borderRadius`,
/// `borderWidth`, `elevation`, `opacity`, `padding`), while semantic colors,
/// icons, and typography are resolved via [NotificationThemeData].
///
/// Subtypes:
/// - [FlatQueueStyle] — surface container with a directional accent bar.
/// - [FilledQueueStyle] — full-background tinted container with automatic
///   foreground contrast.
/// - [OutlinedQueueStyle] — surface container framed by a tinted stroke.
sealed class QueueStyle {
  /// Base constructor for [QueueStyle] archetypes.
  const QueueStyle({
    required this.borderRadius,
    required this.opacity,
    required this.elevation,
    this.padding,
    this.borderWidth,
  });

  /// Corner curvature of the notification container.
  final BorderRadiusGeometry borderRadius;

  /// Surface background opacity in the range `0.0` to `1.0`.
  ///
  /// Values strictly below `1.0` enable translucent glassmorphic backdrop
  /// blurring behind the card.
  final double opacity;

  /// Ambient shadow depth cast beneath each notification card.
  final double elevation;

  /// Internal content padding around card header, body, and actions.
  final EdgeInsetsGeometry? padding;

  /// Stroke width used for outline perimeters ([OutlinedQueueStyle]) or
  /// leading accent bars ([FlatQueueStyle]).
  final double? borderWidth;
}

/// Surface notification container accented by a directional leading bar.
final class FlatQueueStyle extends QueueStyle {
  /// Creates a [FlatQueueStyle] with optional geometry and opacity overrides.
  ///
  /// Defaults to `opacity: 0.7`, `borderRadius: BorderRadiusGeometry.zero`,
  /// `elevation: 3`, and `borderWidth: 4.0`.
  const FlatQueueStyle({
    super.opacity = 0.7,
    super.borderRadius = BorderRadiusGeometry.zero,
    super.elevation = 3,
    super.padding,
    super.borderWidth = 4.0,
  });
}

/// Solid-color tinted notification container with high-contrast text.
final class FilledQueueStyle extends QueueStyle {
  /// Creates a [FilledQueueStyle] with optional geometry and opacity overrides.
  ///
  /// Defaults to `opacity: 0.7`, `borderRadius: BorderRadius.circular(8)`,
  /// `elevation: 3`, and `borderWidth: 1.0`.
  const FilledQueueStyle({
    super.opacity = 0.7,
    super.borderRadius = const BorderRadius.all(Radius.circular(8)),
    super.elevation = 3,
    super.padding,
    super.borderWidth = 1.0,
  });
}

/// Surface notification container framed by a color-tinted border stroke.
final class OutlinedQueueStyle extends QueueStyle {
  /// Creates an [OutlinedQueueStyle] with optional geometry and opacity
  /// overrides.
  ///
  /// Defaults to `opacity: 0.7`, `borderRadius: BorderRadius.circular(8)`,
  /// `elevation: 3`, and `borderWidth: 1.0`.
  const OutlinedQueueStyle({
    super.opacity = 0.7,
    super.borderRadius = const BorderRadius.all(Radius.circular(8)),
    super.elevation = 3,
    super.padding,
    super.borderWidth = 1.0,
  });
}
