part of 'zones.dart';

// ─── Drop Zone Resolvers ───────────────────────────────────────────────────

/// Derives a [PositionDropZone] for each configured relocation target.
///
/// Each target position gets its own zone anchored at its screen location.
/// The current queue position is excluded — you cannot relocate to where you
/// already are.
List<PositionDropZone> zonesFromPositions(
  final Set<QueuePosition> targetPositions,
  final QueuePosition currentPosition,
) =>
    targetPositions
        .where((final p) => p != currentPosition)
        .map((final p) => PositionDropZone(position: p))
        .toList();

/// Derives one [SlotDropZone] per insertion slot in a queue of [itemCount]
/// notifications.
///
/// Slots are numbered `0` (before the first item) through `itemCount` (after
/// the last item). All slots use the same proximity threshold — including the
/// home slot — so the notification can always be dropped back where it came
/// from.
///
/// Anchors are not set here — they are computed and assigned by the feedback
/// widget after layout, once sibling rendered positions are known.
List<SlotDropZone> zonesFromSlots(
  final int itemCount,
  final int currentIndex,
) =>
    List.generate(
      itemCount,
      (final i) => SlotDropZone(targetIndex: i),
    );
