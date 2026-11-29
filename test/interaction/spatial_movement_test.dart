import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/notification/interaction/plugins/plugins.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Unified Spatial Plugin Resolution & Configurations', () {
    test('Reorder resolves to SpatialMovementGesturePlugin in reorder mode',
        () {
      const behavior = Reorder();
      final plugin = behavior.resolvePlugin();

      expect(plugin, isA<SpatialMovementGesturePlugin>());
      final spatial = plugin as SpatialMovementGesturePlugin;
      expect(spatial.allowReorder, isTrue);
      expect(spatial.canRelocate, isFalse);
      expect(spatial.positions, isEmpty);
      expect(spatial.permanent, isFalse);
      expect(spatial.thresholdInPixels, equals(50));
    });

    test('Relocate resolves to SpatialMovementGesturePlugin in relocate mode',
        () {
      final behavior = Relocate.to(
        {QueuePosition.topLeft, QueuePosition.bottomRight},
        permanent: true,
      );
      final plugin = behavior.resolvePlugin();

      expect(plugin, isA<SpatialMovementGesturePlugin>());
      final spatial = plugin as SpatialMovementGesturePlugin;
      expect(spatial.allowReorder, isFalse);
      expect(spatial.canRelocate, isTrue);
      expect(
        spatial.positions,
        containsAll([QueuePosition.topLeft, QueuePosition.bottomRight]),
      );
      expect(spatial.permanent, isTrue);
    });

    test('Relocate.to throws ArgumentError when positions is empty', () {
      expect(
        () => Relocate.to({}),
        throwsArgumentError,
      );
    });

    test(
        'ReorderAndRelocate resolves to SpatialMovementGesturePlugin in '
        'hybrid mode', () {
      final behavior = ReorderAndRelocate.to(
        positions: {QueuePosition.topLeft},
        permanent: false,
        escapeThresholdInPixels: 64.0,
      );
      final plugin = behavior.resolvePlugin();

      expect(plugin, isA<SpatialMovementGesturePlugin>());
      final spatial = plugin as SpatialMovementGesturePlugin;
      expect(spatial.allowReorder, isTrue);
      expect(spatial.canRelocate, isTrue);
      expect(spatial.positions, contains(QueuePosition.topLeft));
      expect(spatial.permanent, isFalse);
      expect(spatial.escapeThresholdInPixels, equals(64.0));
    });

    test(
        'ReorderAndRelocate.to throws ArgumentError '
        'when positions is empty', () {
      expect(
        () => ReorderAndRelocate.to(positions: {}),
        throwsArgumentError,
      );
    });

    test('Legacy plugin typedefs preserve identity with unified engine', () {
      const reorder = Reorder();
      final relocate = Relocate.to({QueuePosition.topLeft});
      final hybrid = ReorderAndRelocate.to(positions: {QueuePosition.topLeft});

      expect(reorder.resolvePlugin(), isA<ReorderGesturePlugin>());
      expect(relocate.resolvePlugin(), isA<RelocateGesturePlugin>());
      expect(hybrid.resolvePlugin(), isA<ReorderRelocateGesturePlugin>());
    });
  });
}
