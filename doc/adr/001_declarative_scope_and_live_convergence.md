# ADR-001: Declarative `NotificationScope` & Live Convergence

- **Status**: Proposed
- **Date**: 2026-12-08
- **Target Version**: `v0.9.0`

---

## Context

In `v0.4.x`–`v0.8.1`, queue and channel configuration (`queues`, `channels`,
`strictChannelLookup`, `maxHistoryEntries`, `a11yOptions`) lives on
`NotificationController` / `ConfigurationManager` and is mutated imperatively
via `controller.reconfigure(...)`.

An empirical audit of the `v0.8.x` pipeline revealed that `reconfigure(...)`
does **not** converge live mounted UI:
1. **`NotificationWidget` factory** merges `channel` and `queue` defaults into
   final fields at `show()` time (`resolvedActions`, `queue`, `channel`),
   discarding override provenance.
2. **`NotificationEntry.queue`** stores another copy at enqueue time.
3. **`QueueCoordinator._mountQueue`** returns early if a queue position is
   already mounted (`_activeQueuesNotifier.value.containsKey(queue.position)`),
   discarding updated `NotificationQueue` config until the queue drains and
   unmounts.
4. **`QueueRelocationEngine`** derives target queues from
   `notification.queue` rather than current configuration.
5. **Drag plugins** (`DragGestureContext`) read `margin` and `maxWidth` live
   from `configuration.getQueue(pos)`, diverging from mounted `QueueWidget`
   layout geometry after a `reconfigure(...)` call.
6. **`NotificationQueue.==`** compares only `position` (for `Set` uniqueness),
   and `NotificationChannel` lacks structural equality, preventing safe diffing.
7. **`_NotificationScopeData.updateShouldNotify`** only notifies on
   `NotificationController` identity change, leaving `CallbackShortcuts` in
   `NotificationScope` and mounted subtrees unaware of updates.

Consequently, calling `controller.reconfigure(...)` while notifications are on
screen (including inside FNQ Studio's `SetupBloc._reconfigureWindow`) produces a
split state where older cards, newer cards, `QueueWidget`, and drag docks each
operate on different configuration snapshots.

---

## Decision

Shift FNQ to a **declarative, single-owner live-convergence model** aligned
with Flutter's `MaterialApp` + `ScaffoldMessenger` pattern:

1. **Declarative Configuration on `NotificationScope` (`Option B`)**:
   - Introduce an immutable `NotificationConfig` value object (holding
     `queues`, `channels`, `strictChannelLookup`, `maxHistoryEntries`,
     `a11yOptions`, and localization overrides).
   - `NotificationScope(config: ..., controller: ..., child: ...)` becomes the
     **single configuration owner**; `NotificationController` becomes an
     optional, pure-Dart command/dispatch/telemetry handle (`show`, `dismiss`,
     `pin`, `snooze`, `relocate`, `pauseQueue`, `getHistory`, `events`).
   - Deprecate/remove `queues`, `channels`, `a11yOptions`, and
     `reconfigure(...)` from `NotificationController` (with a `v0.9.0`
     migration guide). Removing dual ownership prevents parent rebuilds from
     clobbering imperative mutations.
   - Making `controller` optional lets widget-only callers dispatch via
     `NotificationScope.of(context)` without managing controller disposal,
     while enabling Hot Reload styling, `MediaQuery` responsiveness, and
     `Theme`/`Localizations` inheritance inside `MaterialApp.builder`.

2. **The Convergence Principle & 3 Safety Guards**:
   After any config change, mounted queues and cards converge to look and
   behave as if the new configuration had always been in effect, bounded by:
   - **Guard 1 (No information loss)**: Config changes never silently discard
     active notifications. Excess visible cards demote to pending; cards on
     removed or moved default routes migrate cleanly.
   - **Guard 2 (No mid-interaction interruption)**: Structural mutations
     (demotion, migration, gesture plugin swap, closing inline pickers) defer
     while a card has an active drag, open inline composer, or open context
     menu. Safe visual repaints (theme/colors/copy) apply immediately.
   - **Guard 3 (Continuity)**: Reflows and cross-queue moves animate through
     existing queue transitions rather than teleporting.

3. **Unified Internal Pipeline**:
   - **Structural Diff Gate**: Separate visual/routing equality from closure
     and `Widget` instance churn (`defaultActions` callbacks, `defaultIcon`,
     `queueIndicatorBuilder`) so ancestor rebuilds refresh handlers without
     spurious relayouts.
   - **Scoped Propagation (`InheritedModel`)**: Aspect-based subscriptions per
     config slice and `QueuePosition` ensure a `margin` update on `topRight`
     does not rebuild `bottomLeft` or unrelated card interiors.
   - **Late Intent Resolution**: `NotificationWidget` stores intent +
     placement provenance (`channelDefault` vs. `explicitTarget` vs.
     `userRelocated`) and resolves effective properties against current config
     (`notification > channel > queue > default`).
   - **Queue Reconciliation Pass**:
     - Capacity shrink/growth demotes or promotes cards using priority order.
     - Duration changes rescale active `_dismissProgressController` budgets by
       elapsed active fraction (`remaining = newDuration - elapsed`), pausing
       any minimum grace exit until unpaused.

---

## Explicit Policies to Lock Before Implementation

1. **Overflow vs. `maxPendingSize` & Pinned Cards**: Define whether demoted
   visible cards temporarily bypass `maxPendingSize` (strict Guard 1) or
   apply `overflowStrategy`, and whether pinned cards remain immune to
   capacity demotion.
2. **Channel `enabled` Classification**: Explicitly define `enabled == false`
   as an **ingress admission gate** (`show()` drop) rather than dismissing
   already-mounted cards.
3. **Relocation Route Persistence**: Define whether permanent drag-relocated
   queue mappings (`_relocatedQueuePositions`) reset with coordinator/scope
   lifetime or persist on an attached `NotificationController`.

---

## Consequences

- Hot Reload updates card and queue styles immediately without Hot Restart.
- Responsive `MediaQuery` breakpoints and Studio live config editing work
  without `dismissAll()` or imperative `_reconfigureWindow` fan-out.
- Requires a pre-`1.0` breaking API migration (`0.8.x -> 0.9.0`) and a
  carefully engineered closure-safe diff gate to protect 120Hz frame budgets.
