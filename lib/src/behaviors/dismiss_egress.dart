part of 'behaviors.dart';

/// Minimum height baseline used when normalizing vertical dismiss distances
/// so compact banners do not trigger accidental dismissals on short vertical
/// movements.
const double _kMinVerticalEgressExtent = 120.0;

/// Defines directional pathways and spatial boundary policies along which a
/// notification card can be dismissed via swipe or fling gestures.
///
/// Unlike screen-edge drop zones which require dragging across large distances
/// to the display bezels, [DismissEgress] evaluates relative displacement and
/// velocity flick momentum along allowable directional tracks.
///
/// Available egress policies:
/// - [DismissEgress.horizontal] / [DismissEgressHorizontal] — swipe left or
///   right (default)
/// - [DismissEgress.outward] / [DismissEgressOutward] — swipe outward toward
///   the display edge(s) adjacent to the queue anchor
/// - [DismissEgress.any] / [DismissEgressAny] — omnidirectional flick or drag
///   away from rest origin
///
/// Example:
/// ```dart
/// NotificationQueue(
///   position: QueuePosition.topCenter,
///   dragBehavior: const Dismiss(
///     egress: DismissEgress.outward(),
///     dismissThreshold: 0.35,
///     escapeVelocity: 550.0,
///   ),
/// )
/// ```
sealed class DismissEgress {
  const DismissEgress();

  /// Dismisses via horizontal swipe along either the left or right egress
  /// tracks.
  const factory DismissEgress.horizontal({
    final bool allowLeft,
    final bool allowRight,
  }) = DismissEgressHorizontal;

  /// Dismisses strictly outward toward the display edge(s) adjacent to the
  /// queue's [QueuePosition] anchor.
  ///
  /// * Vertical edge centers ([QueuePosition.topCenter] /
  ///   [QueuePosition.bottomCenter]): Swiping **upward** / **downward** commits
  ///   dismissal; horizontal swipes are rubber-band damped.
  /// * Horizontal edge centers ([QueuePosition.centerLeft] /
  ///   [QueuePosition.centerRight]): Swiping **leftward** / **rightward**
  ///   commits dismissal; vertical and inward swipes are damped.
  /// * Corners ([QueuePosition.topLeft], [QueuePosition.topRight],
  ///   [QueuePosition.bottomLeft], [QueuePosition.bottomRight]): Swiping toward
  ///   either adjacent bezel commits dismissal; inward drags are damped.
  const factory DismissEgress.outward() = DismissEgressOutward;

  /// Dismisses when flicked or dragged past the threshold in any direction
  /// away from the queue origin.
  const factory DismissEgress.any() = DismissEgressAny;

  /// Clamps and damps displacement along a forbidden axis using a rubber-band
  /// resistance curve.
  ///
  /// Uses an asymptotic rational function:
  /// `damped = sign(d) * max * (1 - 1 / (1 + |d| / max))`
  ///
  /// This guarantees continuous, smooth damping that asymptotically approaches
  /// [maxDisplacement] without abrupt clipping or velocity discontinuities.
  static double dampAxis(
    final double displacement, {
    final double maxDisplacement = 32.0,
  }) {
    if (displacement == 0) {
      return 0.0;
    }
    final sign = displacement < 0 ? -1.0 : 1.0;
    final abs = displacement.abs();
    return sign * maxDisplacement * (1.0 - 1.0 / (1.0 + abs / maxDisplacement));
  }

  /// Determines whether the directional [vector] (such as a drag displacement
  /// offset or velocity vector) aligns with an allowed egress trajectory for a
  /// notification anchored at [position].
  bool allowsVector(final Offset vector, final QueuePosition position);

  /// Applies viscous elastic damping to the raw displacement [offset] based on
  /// whether the directional movement is permitted by this egress policy for
  /// a notification anchored at [position].
  ///
  /// Allowed axes maintain 1:1 direct tracking, while forbidden axes are
  /// progressively damped with a tactile rubber-band curve.
  Offset applyViscousDamping(
    final Offset offset,
    final QueuePosition position,
  );

  /// Calculates normalized dismissal progress along allowable egress vectors,
  /// where `1.0` represents the commit threshold.
  ///
  /// Returns `0.0` if the displacement does not align with an allowable egress
  /// trajectory.
  double calculateProgress({
    required final Offset offset,
    required final Size cardSize,
    required final QueuePosition position,
    final double distanceFraction = 0.40,
  });

  /// Evaluates whether the user's gesture satisfies either the relative
  /// displacement threshold or the escape velocity threshold along an allowable
  /// egress trajectory.
  ///
  /// Returns `true` if:
  /// 1. The ballistic release [velocity] exceeds [escapeVelocity] in an allowed
  ///    direction, OR
  /// 2. The normalized progress along allowed axes reaches `1.0` (`>=
  ///    distanceFraction`).
  bool isCommit({
    required final Offset offset,
    required final Velocity velocity,
    required final Size cardSize,
    required final QueuePosition position,
    final double distanceFraction = 0.40,
    final double escapeVelocity = 600.0,
  }) {
    final velPixels = velocity.pixelsPerSecond;

    // 1. Velocity Fling Evaluation (Priority Throw)
    if (velPixels.distance >= escapeVelocity &&
        allowsVector(velPixels, position)) {
      return true;
    }

    // 2. Relative Displacement Evaluation
    return calculateProgress(
          offset: offset,
          cardSize: cardSize,
          position: position,
          distanceFraction: distanceFraction,
        ) >=
        1.0;
  }
}

double _horizontalTarget(final Size cardSize, final double distanceFraction) {
  final width = cardSize.width > 0 ? cardSize.width : 300.0;
  return width * distanceFraction;
}

double _verticalTarget(final Size cardSize, final double distanceFraction) {
  final height = cardSize.height > 0 ? cardSize.height : 80.0;
  final effectiveHeight =
      height < _kMinVerticalEgressExtent ? _kMinVerticalEgressExtent : height;
  return effectiveHeight * distanceFraction;
}

/// Dismisses via horizontal swipe along either the left or right egress tracks.
///
/// This is the universal mobile and desktop default.
final class DismissEgressHorizontal extends DismissEgress {
  const DismissEgressHorizontal({
    this.allowLeft = true,
    this.allowRight = true,
  });

  /// Whether swiping leftward is an allowable egress trajectory.
  final bool allowLeft;

  /// Whether swiping rightward is an allowable egress trajectory.
  final bool allowRight;

  @override
  bool allowsVector(final Offset vector, final QueuePosition position) {
    if (vector.dx == 0) {
      return false;
    }
    // Must be primarily horizontal movement
    if (vector.dx.abs() < vector.dy.abs() * 0.75) {
      return false;
    }
    if (vector.dx < 0 && allowLeft) {
      return true;
    }
    if (vector.dx > 0 && allowRight) {
      return true;
    }
    return false;
  }

  @override
  Offset applyViscousDamping(
    final Offset offset,
    final QueuePosition position,
  ) {
    final dx = offset.dx;
    final effectiveDx = (dx < 0 && allowLeft) || (dx > 0 && allowRight)
        ? dx
        : DismissEgress.dampAxis(dx);
    final effectiveDy = DismissEgress.dampAxis(offset.dy);
    return Offset(effectiveDx, effectiveDy);
  }

  @override
  double calculateProgress({
    required final Offset offset,
    required final Size cardSize,
    required final QueuePosition position,
    final double distanceFraction = 0.40,
  }) {
    if (!allowsVector(offset, position)) {
      return 0.0;
    }
    final target = _horizontalTarget(cardSize, distanceFraction);
    return target > 0 ? (offset.dx.abs() / target) : 0.0;
  }
}

/// Dismisses outward toward the display edge(s) adjacent to the queue's
/// [QueuePosition] anchor.
///
/// * Top/bottom center queues exit strictly vertically (`up` / `down`).
/// * Left/right center queues exit strictly horizontally (`left` / `right`).
/// * Corner queues permit exiting toward either adjacent display bezel.
///
/// Inward gestures are progressively damped with elastic resistance so cards
/// cannot be dragged across the viewport interior.
final class DismissEgressOutward extends DismissEgress {
  const DismissEgressOutward();

  @override
  bool allowsVector(final Offset vector, final QueuePosition position) {
    if (vector.distanceSquared == 0) {
      return false;
    }

    final dx = vector.dx;
    final dy = vector.dy;
    final isHorizontalDominant = dx.abs() >= dy.abs();

    return switch (position) {
      QueuePosition.topCenter => dy < 0 && dy.abs() >= dx.abs() * 0.5,
      QueuePosition.bottomCenter => dy > 0 && dy.abs() >= dx.abs() * 0.5,
      QueuePosition.centerLeft => dx < 0 && dx.abs() >= dy.abs() * 0.5,
      QueuePosition.centerRight => dx > 0 && dx.abs() >= dy.abs() * 0.5,
      QueuePosition.topLeft => isHorizontalDominant
          ? (dx < 0 && dy <= dx.abs() * 0.5)
          : (dy < 0 && dx <= dy.abs() * 0.5),
      QueuePosition.topRight => isHorizontalDominant
          ? (dx > 0 && dy <= dx.abs() * 0.5)
          : (dy < 0 && -dx <= dy.abs() * 0.5),
      QueuePosition.bottomLeft => isHorizontalDominant
          ? (dx < 0 && -dy <= dx.abs() * 0.5)
          : (dy > 0 && dx <= dy.abs() * 0.5),
      QueuePosition.bottomRight => isHorizontalDominant
          ? (dx > 0 && -dy <= dx.abs() * 0.5)
          : (dy > 0 && -dx <= dy.abs() * 0.5),
    };
  }

  @override
  Offset applyViscousDamping(
    final Offset offset,
    final QueuePosition position,
  ) {
    final dx = offset.dx;
    final dy = offset.dy;

    final (allowDx, allowDy) = switch (position) {
      QueuePosition.topLeft => (dx < 0, dy < 0),
      QueuePosition.topCenter => (false, dy < 0),
      QueuePosition.topRight => (dx > 0, dy < 0),
      QueuePosition.bottomLeft => (dx < 0, dy > 0),
      QueuePosition.bottomCenter => (false, dy > 0),
      QueuePosition.bottomRight => (dx > 0, dy > 0),
      QueuePosition.centerLeft => (dx < 0, false),
      QueuePosition.centerRight => (dx > 0, false),
    };

    final effectiveDx = allowDx ? dx : DismissEgress.dampAxis(dx);
    final effectiveDy = allowDy ? dy : DismissEgress.dampAxis(dy);
    return Offset(effectiveDx, effectiveDy);
  }

  @override
  double calculateProgress({
    required final Offset offset,
    required final Size cardSize,
    required final QueuePosition position,
    final double distanceFraction = 0.40,
  }) {
    if (!allowsVector(offset, position)) {
      return 0.0;
    }

    final targetX = _horizontalTarget(cardSize, distanceFraction);
    final targetY = _verticalTarget(cardSize, distanceFraction);

    final double nx = switch (position) {
      QueuePosition.topLeft ||
      QueuePosition.centerLeft ||
      QueuePosition.bottomLeft =>
        (offset.dx < 0 && targetX > 0) ? (-offset.dx / targetX) : 0.0,
      QueuePosition.topRight ||
      QueuePosition.centerRight ||
      QueuePosition.bottomRight =>
        (offset.dx > 0 && targetX > 0) ? (offset.dx / targetX) : 0.0,
      QueuePosition.topCenter || QueuePosition.bottomCenter => 0.0,
    };

    final double ny = switch (position) {
      QueuePosition.topLeft ||
      QueuePosition.topCenter ||
      QueuePosition.topRight =>
        (offset.dy < 0 && targetY > 0) ? (-offset.dy / targetY) : 0.0,
      QueuePosition.bottomLeft ||
      QueuePosition.bottomCenter ||
      QueuePosition.bottomRight =>
        (offset.dy > 0 && targetY > 0) ? (offset.dy / targetY) : 0.0,
      QueuePosition.centerLeft || QueuePosition.centerRight => 0.0,
    };

    return sqrt((nx * nx) + (ny * ny));
  }
}

/// Dismisses when flicked or dragged past the threshold in any direction away
/// from the queue origin.
final class DismissEgressAny extends DismissEgress {
  const DismissEgressAny();

  @override
  bool allowsVector(final Offset vector, final QueuePosition position) =>
      vector.distanceSquared > 0;

  @override
  Offset applyViscousDamping(
    final Offset offset,
    final QueuePosition position,
  ) =>
      offset;

  @override
  double calculateProgress({
    required final Offset offset,
    required final Size cardSize,
    required final QueuePosition position,
    final double distanceFraction = 0.40,
  }) {
    if (!allowsVector(offset, position)) {
      return 0.0;
    }
    final targetX = _horizontalTarget(cardSize, distanceFraction);
    final targetY = _verticalTarget(cardSize, distanceFraction);
    final nx = targetX > 0 ? (offset.dx.abs() / targetX) : 0.0;
    final ny = targetY > 0 ? (offset.dy.abs() / targetY) : 0.0;
    return sqrt((nx * nx) + (ny * ny));
  }
}
