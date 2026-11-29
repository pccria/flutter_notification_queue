part of 'widgets.dart';

class ReorderPlaceholder extends StatefulWidget {
  const ReorderPlaceholder({required this.child, super.key});

  final Widget child;

  @override
  State<ReorderPlaceholder> createState() => _ReorderPlaceholderState();
}

class _ReorderPlaceholderState extends State<ReorderPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulse = CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) => AnimatedBuilder(
        animation: _pulse,
        builder: (final context, final child) {
          final opacity = 0.35 + _pulse.value * 0.25;
          return Opacity(
            opacity: opacity,
            child: Stack(
              children: [
                ExcludeSemantics(
                  child: IgnorePointer(
                    child: Opacity(opacity: 0.35, child: widget.child),
                  ),
                ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _DashedBorderPainter(
                      opacity: opacity,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.opacity});

  final double opacity;

  static Path? _cachedPath;
  static Size? _cachedSize;

  @override
  void paint(final Canvas canvas, final Size size) {
    const radius = Radius.circular(12);
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    if (_cachedPath == null || _cachedSize != size) {
      _cachedSize = size;
      _cachedPath = _buildDashedPath(size, radius);
    }

    canvas.drawPath(_cachedPath!, paint);
  }

  Path _buildDashedPath(final Size size, final Radius radius) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(4, 4, size.width - 8, size.height - 8),
      radius,
    );
    final sourcePath = Path()..addRRect(rrect);
    final dashedPath = Path();
    const dashWidth = 6.0;
    const dashSpace = 4.0;

    final metrics = sourcePath.computeMetrics();
    for (final metric in metrics) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = (distance + dashWidth).clamp(0, metric.length);
        dashedPath.addPath(
          metric.extractPath(distance, end as double),
          Offset.zero,
        );
        distance += dashWidth + dashSpace;
      }
    }
    return dashedPath;
  }

  @override
  bool shouldRepaint(final _DashedBorderPainter old) => old.opacity != opacity;
}

/// Wraps the dragged notification to give it a "lifted" appearance
/// under continuous spring physics.
class LiftedFeedback extends StatefulWidget {
  const LiftedFeedback({
    required this.child,
    required this.passedThreshold,
    required this.nearestProgress,
    required this.widgetSize,
    required this.springPhysics,
    this.isRelocatingTarget = false,
    this.fsm,
    super.key,
  });

  final Widget child;
  final bool passedThreshold;
  final double nearestProgress;
  final Size widgetSize;
  final SpringPhysicsConfiguration springPhysics;
  final bool isRelocatingTarget;
  final GestureStateMachine? fsm;

  @override
  State<LiftedFeedback> createState() => _LiftedFeedbackState();
}

class _LiftedFeedbackState extends State<LiftedFeedback>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double? _lastTargetScale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      lowerBound: 0.5,
      upperBound: 1.5,
      value: 1.0,
    );
    widget.fsm?.addListener(_onFsmChanged);
    _animateToTarget();
  }

  void _onFsmChanged() {
    _animateToTarget();
  }

  @override
  void didUpdateWidget(covariant final LiftedFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fsm != widget.fsm) {
      oldWidget.fsm?.removeListener(_onFsmChanged);
      widget.fsm?.addListener(_onFsmChanged);
    }
    if (oldWidget.passedThreshold != widget.passedThreshold ||
        oldWidget.nearestProgress != widget.nearestProgress ||
        oldWidget.isRelocatingTarget != widget.isRelocatingTarget ||
        oldWidget.fsm != widget.fsm) {
      _animateToTarget();
    }
  }

  void _animateToTarget() {
    final bool engaged = widget.nearestProgress > 0.3;
    final double baseScale = widget.isRelocatingTarget
        ? 0.94
        : widget.passedThreshold
            ? 0.96
            : engaged
                ? 1.06
                : 1.04;
    final double targetScale =
        widget.fsm?.getActiveScale(baseScale) ?? baseScale;
    if (_lastTargetScale == targetScale) {
      return;
    }
    _lastTargetScale = targetScale;

    final simulation = SpringSimulation(
      widget.springPhysics.toSpringDescription(),
      _controller.value,
      targetScale,
      0.0,
    );

    _controller.animateWith(simulation);
  }

  @override
  void dispose() {
    widget.fsm?.removeListener(_onFsmChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    final bool committed = widget.passedThreshold || widget.isRelocatingTarget;
    final bool engaged = widget.nearestProgress > 0.3 || committed;
    final double opacity = widget.isRelocatingTarget
        ? 0.94
        : widget.passedThreshold
            ? 0.5
            : 1.0;

    final Color glowColor = committed
        ? Colors.green
        : engaged
            ? Colors.blue
            : Colors.transparent;

    final double glowSpread = committed
        ? 4.0
        : engaged
            ? 2.0
            : 0.0;

    final Color shadowColor = Colors.black.withValues(alpha: 0.25);
    final double shadowBlur = committed ? 8.0 : 20.0;
    final double shadowSpread = committed ? 0.0 : 4.0;
    final Offset shadowOffset =
        committed ? const Offset(0, 2) : const Offset(0, 8);

    return AnimatedBuilder(
      animation: _controller,
      builder: (final context, final child) => Transform.scale(
        scale: _controller.value,
        child: AnimatedOpacity(
          opacity: opacity,
          duration: const Duration(milliseconds: 200),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            width: widget.widgetSize.width > 0 ? widget.widgetSize.width : null,
            height:
                widget.widgetSize.height > 0 ? widget.widgetSize.height : null,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: shadowColor,
                  blurRadius: shadowBlur,
                  spreadRadius: shadowSpread,
                  offset: shadowOffset,
                ),
                BoxShadow(
                  color: glowColor.withValues(alpha: engaged ? 0.45 : 0.0),
                  blurRadius: 24,
                  spreadRadius: glowSpread,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(
                  widget.isRelocatingTarget
                      ? _kIdentityMatrix
                      : widget.passedThreshold
                          ? _kDesatMatrix
                          : engaged
                              ? _kSlightDesatMatrix
                              : _kIdentityMatrix,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Identity matrix — no color change.
const List<double> _kIdentityMatrix = [
  1, 0, 0, 0, 0, //
  0, 1, 0, 0, 0,
  0, 0, 1, 0, 0,
  0, 0, 0, 1, 0,
];

// 50% desaturation — engaged (approaching a slot).
const List<double> _kSlightDesatMatrix = [
  0.67, 0.21, 0.07, 0, 0, //
  0.17, 0.72, 0.07, 0, 0,
  0.17, 0.21, 0.57, 0, 0,
  0.00, 0.00, 0.00, 1, 0,
];

// ~80% desaturation — committed (will drop on release).
const List<double> _kDesatMatrix = [
  0.33, 0.34, 0.33, 0, 0, //
  0.33, 0.34, 0.33, 0, 0,
  0.33, 0.34, 0.33, 0, 0,
  0.00, 0.00, 0.00, 1, 0,
];
