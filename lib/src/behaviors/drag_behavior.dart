part of 'behaviors.dart';

/// The default distance (in pixels) from the screen edge required to trigger
/// a drag behavior (relocate or dismiss).
///
/// Defaults to 50 logical pixels.
const int kDefaultQueueDragBehaviorThreshold = 50;

// Phantom markers (internal, not exposed to users)
class OnDrag {}

class OnLongPress {}

/// Base class for drag and long-press drag gesture behaviors configured on a
/// `NotificationQueue` (or per notification).
///
/// Variants:
/// - [Dismiss] — directional swipe/fling dismissal along [DismissEgress].
/// - [Reorder] — in-queue slot reordering.
/// - [Relocate] — cross-queue drag relocation to target [QueuePosition]s.
/// - [ReorderAndRelocate] — local slot reordering plus cross-queue relocation.
/// - [Disabled] — disables drag interaction for that gesture slot.
sealed class QueueNotificationBehavior<T> {
  /// Base constructor for queue notification drag behaviors.
  const QueueNotificationBehavior({
    required this.thresholdInPixels,
    this.springPhysics = const SpringPhysicsConfiguration.premium(),
  }) : assert(
          thresholdInPixels >= kDefaultQueueDragBehaviorThreshold,
          'thresholdInPixels must be greater than '
          'kDefaultQueueBehaviorThreshold Pixels',
        );

  /// Proximity threshold (in logical pixels) used for target hit detection.
  final int thresholdInPixels;

  /// Configuration for physical spring simulations during snap-back.
  final SpringPhysicsConfiguration springPhysics;
}

/// Relocates the notification to one of the designated [positions].
///
/// Dragging a notification over a live destination queue target transfers the
/// card into that queue's stack. When [permanent] is `true`, future traffic and
/// active sibling cards migrate permanently to the destination anchor.
final class Relocate<T> extends QueueNotificationBehavior<T> {
  const Relocate._({
    required this.positions,
    this.permanent = false,
    super.thresholdInPixels = kDefaultQueueDragBehaviorThreshold,
    super.springPhysics = const SpringPhysicsConfiguration.premium(),
  });

  /// Creates a [Relocate] behavior targeting non-empty destination [positions].
  factory Relocate.to(
    final Set<QueuePosition> positions, {
    final bool permanent = false,
    final SpringPhysicsConfiguration springPhysics =
        const SpringPhysicsConfiguration.premium(),
  }) {
    if (positions.isEmpty) {
      throw ArgumentError.value(
        positions,
        'positions',
        'positions must not be empty',
      );
    }
    return Relocate._(
      positions: positions.toSet(),
      permanent: permanent,
      springPhysics: springPhysics,
    );
  }

  /// Target [QueuePosition] anchors eligible to receive relocated cards.
  final Set<QueuePosition> positions;

  /// Whether relocating to a new position permanently redirects the queue
  /// and migrates remaining notifications to the new destination.
  final bool permanent;
}

/// Dismisses the notification via directional swipe or ballistic fling
/// gestures.
///
/// Dismisses the notification when dragged or flicked past [dismissThreshold]
/// or [escapeVelocity] along allowed pathways configured by [egress].
final class Dismiss<T> extends QueueNotificationBehavior<T> {
  /// Creates a directional swipe-to-dismiss behavior.
  const Dismiss({
    super.thresholdInPixels = kDefaultQueueDragBehaviorThreshold,
    super.springPhysics = const SpringPhysicsConfiguration.premium(),
    this.egress = const DismissEgress.horizontal(),
    this.dismissThreshold = 0.40,
    this.escapeVelocity = 600.0,
    this.enableTilt = true,
    this.showUnderlay = true,
    this.dismissIcon,
    this.dismissColor,
  });

  /// The directional egress policy that determines the trajectories and
  /// boundaries along which the notification card can be dismissed.
  ///
  /// Defaults to [DismissEgress.horizontal].
  final DismissEgress egress;

  /// The fraction of the card dimension (width or height) that the user must
  /// drag past to commit dismissal if release velocity is below
  /// [escapeVelocity].
  ///
  /// Defaults to `0.40` (40% of the card's dimension).
  final double dismissThreshold;

  /// The minimum ballistic release velocity in logical pixels per second
  /// that commits dismissal regardless of displacement distance.
  ///
  /// Defaults to `600.0` px/s.
  final double escapeVelocity;

  /// Whether the card tilts dynamically during horizontal dragging.
  ///
  /// Defaults to `true`.
  final bool enableTilt;

  /// Whether an egress underlay channel reveals behind the card in the vacated
  /// slot as the user drags.
  ///
  /// Defaults to `true`.
  final bool showUnderlay;

  /// An optional custom icon or widget to render inside the egress underlay
  /// channel. If null, a clean close icon is used.
  final Widget? dismissIcon;

  /// An optional custom accent color for the egress underlay channel. If null,
  /// the ambient theme's error color is used.
  final Color? dismissColor;

  /// Resolves the effective egress policy for this dismiss behavior.
  DismissEgress get effectiveEgress => egress;
}

/// Reorders the notification within its current queue.
///
/// When the user drags the notification, slot targets appear between all
/// notifications in the stack. Dropping onto a slot moves this notification
/// to that index.
final class Reorder<T> extends QueueNotificationBehavior<T> {
  /// Creates an in-queue slot reordering behavior.
  const Reorder({
    super.thresholdInPixels = kDefaultQueueDragBehaviorThreshold,
    super.springPhysics = const SpringPhysicsConfiguration.premium(),
  });
}

/// Reorders within the current queue or relocates to remote queue positions
/// with fine-grained slot insertion.
final class ReorderAndRelocate<T> extends QueueNotificationBehavior<T> {
  const ReorderAndRelocate._({
    required this.positions,
    this.permanent = false,
    super.thresholdInPixels = kDefaultQueueDragBehaviorThreshold,
    super.springPhysics = const SpringPhysicsConfiguration.premium(),
    this.escapeThresholdInPixels = 80.0,
  });

  /// Creates a hybrid [ReorderAndRelocate] behavior targeting non-empty
  /// destination [positions].
  factory ReorderAndRelocate.to({
    required final Set<QueuePosition> positions,
    final bool permanent = false,
    final double escapeThresholdInPixels = 80.0,
    final SpringPhysicsConfiguration springPhysics =
        const SpringPhysicsConfiguration.premium(),
  }) {
    if (positions.isEmpty) {
      throw ArgumentError.value(
        positions,
        'positions',
        'positions must not be empty',
      );
    }
    return ReorderAndRelocate._(
      positions: positions.toSet(),
      permanent: permanent,
      escapeThresholdInPixels: escapeThresholdInPixels,
      springPhysics: springPhysics,
    );
  }

  /// Target [QueuePosition] anchors eligible to receive relocated cards.
  final Set<QueuePosition> positions;

  /// Whether relocating to a new position permanently redirects the queue
  /// and migrates remaining notifications to the new destination.
  final bool permanent;

  /// Pixels beyond the source queue's rendered bounding box at which the
  /// system switches from Reorder to Relocate mode.
  final double escapeThresholdInPixels;
}

/// Disables drag interaction for the associated gesture trigger.
final class Disabled<T> extends QueueNotificationBehavior<T> {
  /// Creates a disabled drag interaction behavior.
  const Disabled()
      : super(
          thresholdInPixels: kDefaultQueueDragBehaviorThreshold,
          springPhysics: const SpringPhysicsConfiguration(),
        );
}

/// Drag behavior triggered on pointer long-press.
typedef LongPressDragBehavior = QueueNotificationBehavior<OnLongPress>;

/// Drag behavior triggered on immediate pointer drag/pan.
typedef DragBehavior = QueueNotificationBehavior<OnDrag>;
