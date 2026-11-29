part of 'plugins.dart';

/// Unified gesture plugin implementing continuous spatial movement behaviors,
/// including intra-queue slot reordering, inter-queue relocation, and hybrid
/// reorder-relocate with cross-queue slot targeting.
class SpatialMovementGesturePlugin extends NotificationGesturePlugin {
  const SpatialMovementGesturePlugin({
    required this.sourceBehavior,
    required this.positions,
    required this.allowReorder,
    required this.permanent,
    required this.escapeThresholdInPixels,
    required this.thresholdInPixels,
    required this.springPhysics,
  });

  factory SpatialMovementGesturePlugin.fromReorder(final Reorder behavior) =>
      SpatialMovementGesturePlugin(
        sourceBehavior: behavior,
        positions: const {},
        allowReorder: true,
        permanent: false,
        escapeThresholdInPixels: 80.0,
        thresholdInPixels: behavior.thresholdInPixels,
        springPhysics: behavior.springPhysics,
      );

  factory SpatialMovementGesturePlugin.fromRelocate(final Relocate behavior) =>
      SpatialMovementGesturePlugin(
        sourceBehavior: behavior,
        positions: behavior.positions,
        allowReorder: false,
        permanent: behavior.permanent,
        escapeThresholdInPixels: behavior.thresholdInPixels.toDouble(),
        thresholdInPixels: behavior.thresholdInPixels,
        springPhysics: behavior.springPhysics,
      );

  factory SpatialMovementGesturePlugin.fromReorderAndRelocate(
    final ReorderAndRelocate behavior,
  ) =>
      SpatialMovementGesturePlugin(
        sourceBehavior: behavior,
        positions: behavior.positions,
        allowReorder: true,
        permanent: behavior.permanent,
        escapeThresholdInPixels: behavior.escapeThresholdInPixels,
        thresholdInPixels: behavior.thresholdInPixels,
        springPhysics: behavior.springPhysics,
      );

  final QueueNotificationBehavior sourceBehavior;
  final Set<QueuePosition> positions;
  final bool allowReorder;
  final bool permanent;
  final double escapeThresholdInPixels;
  final int thresholdInPixels;
  final SpringPhysicsConfiguration springPhysics;

  bool get canRelocate => positions.isNotEmpty;

  @override
  void onDragStart(final DragGestureContext ctx) {
    final position = ctx.notification.queue.position;
    final coordinator = ctx.notification.effectiveCoordinator;
    final queueKey = coordinator.getWidgetKey(position);
    final queueState = queueKey.currentState;
    final itemCount = queueState?.itemCount ?? 1;
    final currentIndex = queueState?.indexOf(ctx.notification) ?? 0;

    coordinator.bringToFront(position);
    if (canRelocate) {
      coordinator.setInteractionFocus(
        source: position,
        target: position,
      );
    }
    ctx.notification.key.currentState?.pauseDismissTimer();

    if (allowReorder) {
      queueState?.startDragReorder(ctx.notification.id, currentIndex);
      ctx
        ..activeZoneIndex = null
        ..activeReorderZones = zonesFromSlots(itemCount, currentIndex);
    }
    ctx.overlayPortalController.show();

    if (canRelocate) {
      // Capture geometry snapshots across candidate remote queues at lift-off
      final snapshots = <QueuePosition, QueueGeometrySnapshot>{};
      if (queueState != null) {
        snapshots[position] = queueState.getGeometrySnapshot();
      }
      for (final targetPos in positions) {
        if (targetPos == position) {
          continue;
        }
        final targetState = coordinator.getWidgetKey(targetPos).currentState;
        if (targetState != null) {
          snapshots[targetPos] = targetState.getGeometrySnapshot();
        }
      }
      ctx
        ..dropSnapshots = snapshots
        ..candidateDockRects = _computeCandidateDockRects(
          ctx,
          positions,
        );
    }
  }

  @override
  void onDragUpdate(
    final DragGestureContext ctx,
    final DragUpdateDetails details,
  ) {
    final position = ctx.notification.queue.position;
    final coordinator = ctx.notification.effectiveCoordinator;
    final homeState = coordinator.getWidgetKey(position).currentState;
    final pointer = details.globalPosition;

    if (!canRelocate) {
      if (ctx.fsm.value case GestureReordering(:final targetSlotIndex?)) {
        homeState?.updateDragTarget(targetSlotIndex);
      }
      return;
    }

    final previousTarget = switch (ctx.fsm.value) {
      GestureRearranging(:final target) => target,
      _ => const NoTarget(),
    };

    // Lazily refresh remote snapshots if a queue mutated mid-drag
    var snapshotsChanged = false;
    final snapshots = ctx.dropSnapshots ??= {};
    for (final targetPos in positions) {
      if (targetPos == position) {
        continue;
      }
      final remoteState = coordinator.getWidgetKey(targetPos).currentState;
      if (remoteState == null) {
        if (snapshots.remove(targetPos) != null) {
          snapshotsChanged = true;
        }
      } else {
        final existing = snapshots[targetPos];
        if (existing == null ||
            existing.layoutVersion != remoteState.layoutVersion) {
          snapshots[targetPos] = remoteState.getGeometrySnapshot();
          snapshotsChanged = true;
        }
      }
    }
    if (snapshotsChanged || ctx.candidateDockRects == null) {
      ctx.candidateDockRects = _computeCandidateDockRects(
        ctx,
        positions,
      );
    }

    final cardHeight = ctx.fsm.cardRect.height > 0
        ? ctx.fsm.cardRect.height
        : (ctx.dragStartData?.widgetSize.height ?? 80.0);

    final target = resolveTarget(
      pointer: pointer,
      homePosition: position,
      snapshots: snapshots,
      previousTarget: previousTarget,
      candidatePositions: positions,
      candidateDockRects: ctx.candidateDockRects ?? const {},
      screenSize: ctx.screenSize,
      escapeThreshold:
          allowReorder ? escapeThresholdInPixels : thresholdInPixels.toDouble(),
      incomingHeight: cardHeight,
      allowHomeReorder: allowReorder,
      allowSlotTargeting: allowReorder,
    );

    if (_didDiscreteTargetChange(previousTarget, target)) {
      HapticFeedback.selectionClick();
    }

    // Update dynamic Z-axis focus across active queues
    final focusTarget = switch (target) {
      SlotTarget(:final position) => position,
      QueueTarget(:final position) => position,
      NoTarget() => null,
    };
    coordinator.setInteractionFocus(source: position, target: focusTarget);

    // Drive FSM with resolved target
    ctx.fsm.update(
      delta: details.delta,
      globalPosition: pointer,
      target: target,
    );

    // Sync queue gap previews and remote container hover
    if (target is SlotTarget) {
      if (target.position == position) {
        // Home reorder gap
        homeState?.updateDragTarget(target.gapIndex);
        for (final remotePos in positions) {
          if (remotePos != position) {
            coordinator
                .getWidgetKey(remotePos)
                .currentState
                ?.clearExternalDrop();
          }
        }
      } else {
        // Remote queue slot preview
        homeState?.clearDragTarget();
        final remoteState =
            coordinator.getWidgetKey(target.position).currentState;
        remoteState?.previewExternalDrop(
          targetIndex: target.gapIndex,
          incomingHeight: cardHeight,
          progress: target.progress,
          pointer: pointer,
          incomingGroupKey: ctx.notification.resolvedGroupKey,
        );
        for (final otherPos in positions) {
          if (otherPos != position && otherPos != target.position) {
            coordinator
                .getWidgetKey(otherPos)
                .currentState
                ?.clearExternalDrop();
          }
        }
      }
    } else if (target is QueueTarget && target.position != position) {
      homeState?.clearDragTarget();
      final remoteState =
          coordinator.getWidgetKey(target.position).currentState;
      remoteState?.previewExternalHover(
        progress: target.progress,
        pointer: pointer,
        incomingGroupKey: ctx.notification.resolvedGroupKey,
      );
      for (final otherPos in positions) {
        if (otherPos != position && otherPos != target.position) {
          coordinator.getWidgetKey(otherPos).currentState?.clearExternalDrop();
        }
      }
    } else {
      homeState?.clearDragTarget();
      for (final remotePos in positions) {
        if (remotePos != position) {
          coordinator.getWidgetKey(remotePos).currentState?.clearExternalDrop();
        }
      }
    }
  }

  @override
  void onDragEnd(
    final DragGestureContext ctx,
    final DraggableDetails details,
  ) {
    final position = ctx.notification.queue.position;
    final coordinator = ctx.notification.effectiveCoordinator;
    final homeState = coordinator.getWidgetKey(position).currentState;

    if (allowReorder) {
      homeState?.endDragReorder();
    }
    if (canRelocate) {
      coordinator.clearInteractionFocus();
      for (final remotePos in positions) {
        if (remotePos != position) {
          coordinator.getWidgetKey(remotePos).currentState?.clearExternalDrop();
        }
      }
    }

    final pointer = ctx.fsm.pointerPosition ?? details.offset;
    final state = ctx.fsm.value;
    bool moved = false;

    if (canRelocate) {
      DropTarget? target = state is GestureRearranging ? state.target : null;
      if (target == null && ctx.dropSnapshots != null) {
        final cardHeight = ctx.fsm.cardRect.height > 0
            ? ctx.fsm.cardRect.height
            : (ctx.dragStartData?.widgetSize.height ?? 80.0);
        target = resolveTarget(
          pointer: pointer,
          homePosition: position,
          snapshots: ctx.dropSnapshots!,
          previousTarget: const NoTarget(),
          candidatePositions: positions,
          candidateDockRects: ctx.candidateDockRects ?? const {},
          screenSize: ctx.screenSize,
          escapeThreshold: allowReorder
              ? escapeThresholdInPixels
              : thresholdInPixels.toDouble(),
          incomingHeight: cardHeight,
          allowHomeReorder: allowReorder,
          allowSlotTargeting: allowReorder,
        );
      }

      if (target != null) {
        if (target is SlotTarget) {
          HapticFeedback.mediumImpact();
          coordinator.moveWidget(
            ctx.notification,
            toPosition: target.position,
            targetIndex: target.gapIndex,
            permanent: permanent,
          );
          moved = true;
        } else if (target is QueueTarget && target.position != position) {
          HapticFeedback.mediumImpact();
          coordinator.moveWidget(
            ctx.notification,
            toPosition: target.position,
            permanent: permanent,
          );
          moved = true;
        }
      }
    }

    // Fallback: If not committed through GestureRearranging / resolveTarget
    if (!moved) {
      if (allowReorder) {
        final reorderZones = ctx.activeReorderZones ?? [];
        final passedReorder = ctx.passedThreshold(
          pointer,
          thresholdInPixels,
          reorderZones,
        );
        if (passedReorder) {
          final nearestZoneIdx =
              ctx.nearestZoneIndexWithHysteresis(pointer, reorderZones);
          if (nearestZoneIdx != null) {
            HapticFeedback.mediumImpact();
            coordinator.reorderWidget(
              ctx.notification,
              reorderZones[nearestZoneIdx].targetIndex,
            );
            moved = true;
          }
        }
      }

      if (!moved && canRelocate) {
        final relocateZones =
            ctx.getZones(sourceBehavior, position).cast<PositionDropZone>();
        final hitPosition = relocateZones
            .where(
              (final z) => z.isHit(
                pointer,
                ctx.screenSize,
                thresholdInPixels.toDouble(),
              ),
            )
            .firstOrNull;
        if (hitPosition != null && hitPosition.position != position) {
          HapticFeedback.mediumImpact();
          coordinator.relocateWidget(
            ctx.notification,
            hitPosition.position,
            permanent: permanent,
          );
          moved = true;
        }
      }
    }

    ctx
      ..dropSnapshots = null
      ..candidateDockRects = null
      ..activeReorderZones = null
      ..activeZoneIndex = null;
    ctx.notification.key.currentState?.unfocus();
    if (!moved) {
      ctx.notification.key.currentState?.initDismissTimer();
    }
    ctx.overlayPortalController.hide();
  }

  @override
  Widget buildFeedback(final DragGestureContext ctx) {
    final pointer = ctx.fsm.pointerPosition;
    final position = ctx.notification.queue.position;
    final queueKey =
        ctx.notification.effectiveCoordinator.getWidgetKey(position);
    final queueState = queueKey.currentState;
    final currentIndex = queueState?.indexOf(ctx.notification) ?? 0;

    final state = ctx.fsm.value;
    final isRelocating = canRelocate &&
        switch (state) {
          GestureRearranging(:final target) => target is QueueTarget ||
              (target is SlotTarget && target.position != position),
          GestureRelocating() => true,
          _ => false,
        };

    final zones = ctx.activeReorderZones ?? [];
    final passedThreshold = allowReorder &&
        ctx.passedThreshold(
          pointer,
          thresholdInPixels,
          zones,
        );

    final (nearestProgress, int? targetSlot) = switch (state) {
      GestureRearranging(:final target) => switch (target) {
          SlotTarget(:final progress, :final gapIndex) => (progress, gapIndex),
          QueueTarget(:final progress) => (progress, null),
          NoTarget() => (0.0, null),
        },
      GestureReordering(:final progress, :final targetSlotIndex) => (
          progress,
          targetSlotIndex,
        ),
      GestureRelocating(:final progress) => (progress, null),
      _ => (0.0, null),
    };
    final nearestIndex = _resolveSlotIndex(zones, targetSlot);

    final showRelocationDocks = !allowReorder ||
        (canRelocate &&
            (isRelocating ||
                (state is GestureRearranging && state.target is NoTarget)));

    final suppressedPositions = <QueuePosition>{
      if (ctx.dropSnapshots != null)
        for (final entry in ctx.dropSnapshots!.entries)
          if (entry.key != position && entry.value.cardRects.isNotEmpty)
            entry.key,
    };

    final isRelocatingLocked = canRelocate &&
        switch (state) {
          GestureRearranging(:final target) => !allowReorder
              ? (target is QueueTarget &&
                  target.position != position &&
                  target.progress >= 0.72)
              : (target is QueueTarget ||
                  (target is SlotTarget &&
                      target.position != position &&
                      target.progress >= 0.45)),
          _ => false,
        };

    return OverlayPortal(
      controller: ctx.overlayPortalController,
      overlayChildBuilder: (final context) => LayoutBuilder(
        builder: (final context, final constraints) => showRelocationDocks
            ? RelocationTargets(
                targets: positions,
                currentPosition: position,
                screenSize: constraints.biggest,
                gestureState: ctx.gestureState,
                threshold: thresholdInPixels.toDouble(),
                dockRects: ctx.candidateDockRects ?? const {},
                suppressedPositions: suppressedPositions,
              )
            : ReorderTargets(
                draggedIndex: currentIndex,
                zones: zones,
                itemKeys: queueState?.itemGlobalKeys ?? [],
                passedThreshold: passedThreshold,
                nearestIndex: nearestIndex,
                gestureState: ctx.gestureState,
                ghostChild: ctx.buildDummyGhost(
                  ctx.dragStartData?.widgetSize ?? Size.zero,
                ),
              ),
      ),
      child: LiftedFeedback(
        passedThreshold: passedThreshold,
        nearestProgress: nearestProgress,
        isRelocatingTarget: isRelocatingLocked,
        widgetSize: ctx.dragStartData?.widgetSize ?? Size.zero,
        springPhysics: springPhysics,
        fsm: ctx.fsm,
        child: isRelocating && !isRelocatingLocked
            ? AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOut,
                opacity: 0.85,
                child: ctx.notification,
              )
            : ctx.notification,
      ),
    );
  }
}

/// Backward compatibility typedefs for pre-v0.8.0 gesture plugin names.
typedef ReorderGesturePlugin = SpatialMovementGesturePlugin;
typedef RelocateGesturePlugin = SpatialMovementGesturePlugin;
typedef ReorderRelocateGesturePlugin = SpatialMovementGesturePlugin;
