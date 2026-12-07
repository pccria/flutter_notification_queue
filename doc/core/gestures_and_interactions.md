# Gestures & Spatial Interactions

This document details the gesture processing architecture, finite state
machine (FSM), spatial egress physics, and interaction taxonomy implemented in
`flutter_notification_queue` (FNQ).

---

## 1. Interaction Design Philosophy & Taxonomy

Standard notification libraries treat gestures as disconnected callbacks. FNQ
organizes card interactions into three distinct, physical interaction pillars:

1. **Spatial Egress (`Dismiss`)**:
   Physical exit along card-centric vector pathways (`DismissEgress`) governed
   by dual thresholds (displacement fraction and ballistic velocity), tactile
   tilt, in-slot reveal underlays, and detached inertial flight.
2. **Spatial Movement (`Reorder` & `Relocate`)**:
   Translating cards across physical slots. Dragging within the home queue is
   slot reordering; dragging across screen boundaries into sibling queues is
   relocation. Both share the same underlying spatial mechanics.
3. **Card Actions & Retention (`NotificationAction`)**:
   Footer controls (`Button`, `Pin`, `Snooze`, `Reply`) plus desktop context
   menus and keyboard shortcuts that act on, pin, snooze, or reply inline
   without altering the card's physical queue slot gestures.

---

## 2. Gesture Finite State Machine (FSM)

All card gestures are orchestrated through a deterministic state machine
preventing race conditions between dismiss, reorder, and relocation flows:

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Dragging: PanStart / PointerDown
    Dragging --> Relocating: Pointer crosses relocation target threshold
    Dragging --> Dismissing: Pan projects onto allowed DismissEgress vector
    Dragging --> SnappingBack: Pointer released below commitment threshold

    Relocating --> SlotInsertCommit: Pointer released over valid drop slot
    Relocating --> SnappingBack: Pointer released outside valid targets

    Dismissing --> FlightCommit: Release exceeds displacement or escape velocity
    Dismissing --> SnappingBack: Release fails both thresholds

    FlightCommit --> [*]: Coasts off-screen via EgressFlightOverlay
    SlotInsertCommit --> Idle: Injected into destination queue
    SnappingBack --> Idle: Animated spring-back to home slot
```

### State Definitions & Transitions

- **`Idle`**: Initial resting state. Normal countdown and hover active.
- **`Dragging`**: Pointer down & threshold exceeded. Timer paused; tilt active.
- **`Dismissing`**: Drag vector matches `DismissEgress`. Underlay revealed.
- **`Relocating`**: Drag enters target queue. Queue freezes; gap opens.
- **`FlightCommit`**: Release past threshold. Detached to flight overlay.
- **`SlotInsertCommit`**: Release over slot. Transferred to target queue.
- **`SnappingBack`**: Release sub-threshold. Spring animation restores card.

---

## 3. Dismissal & Spatial Egress

Dismiss gestures are configured via `dragBehavior: const Dismiss(...)` (or
`longPressDragBehavior`) on `NotificationQueue`.

### 3.1. Egress Vectors (`DismissEgress`)
FNQ supports three orthogonal egress models:

- **`DismissEgress.horizontal({allowLeft, allowRight})`**:
  Allows horizontal swipes left and/or right (default). Standard for toasts and
  list notifications.
- **`DismissEgress.outward()`**:
  Swipes outward toward the display edge(s) adjacent to the queue anchor
  (`topCenter` → up, `bottomCenter` → down, `centerLeft` → left,
  `centerRight` → right, corners → either adjacent bezel). Inward swipes are
  rubber-band damped.
- **`DismissEgress.any()`**:
  Omnidirectional dismissal along any 360-degree angle.

### 3.2. Dual-Threshold Commitment
A dismiss gesture commits to exit flight if *either* condition is met:

1. **Normalized Displacement (`dismissThreshold`)**:
   `calculateProgress(...) >= 1.0` where `dismissThreshold` defaults to `0.40`
   (40% of card width horizontally, or 40% of `max(cardHeight, 120.0)`
   vertically, combined via $\sqrt{n_x^2 + n_y^2}$ for continuous diagonal
   response).
2. **Ballistic Escape Velocity (`escapeVelocity`)**:
   `releaseVelocity >= escapeVelocity` (default: `600.0` dp/second) along an
   allowed egress vector.

### 3.3. Tactile Feedback: Tilt & Underlays
- **Dynamic Angular Tilt (`enableTilt: true`)**:
  As the card is dragged horizontally, a subtle angular rotation (up to ±10°) is
  applied proportional to damped displacement:
  $$
  \theta = \text{clamp}(\Delta x_{\text{damped}} / W, -1, 1) \cdot \frac{10\pi}{180}
  $$
- **Reveal Underlay (`showUnderlay: true`)**:
  Beneath the moving card, an `EgressUnderlay` renders in the vacated slot.
  It displays a directional icon (e.g. `Icons.delete_outline`) whose opacity
  and scale track gesture progress.

### 3.4. Inertial Flight Overlay (`EgressFlightOverlay`)
When a card commits to dismissal:
1. The card widget detaches from the `QueueWidget` hierarchy and mounts in a
   dedicated `OverlayPortalController`.
2. The card continues coasting along its release vector at its measured exit
   velocity, decelerating with natural physics.
3. Concurrently, the source queue stack collapses the vacant slot immediately.
   Users do not wait for exit animations before interacting with remaining
   cards.

---

## 4. Spatial Movement (Reorder & Relocate)

Spatial movement encompasses any gesture where the user picks up a notification
card and moves it to another physical slot.

### 4.1. The Single Underlying Continuum
In traditional thinking, in-queue reordering and cross-queue relocation are
treated as separate behaviors. In FNQ's spatial architecture, they are two
points along the same continuum:
- **Local Movement (In-Queue Reorder)**:
  Dragging a card within the boundaries of its current queue shifts neighboring
  cards to preview the new insertion index (`const Reorder()`).
- **Cross-Queue Movement (Relocate)**:
  Dragging a card across the screen into a designated sibling queue opens an
  insertion gap in the target queue (`Relocate.to({...})`).
- **Hybrid Movement (`ReorderAndRelocate.to(...)`)**:
  Reorders locally while within the queue bounding box, but transitions into
  cross-queue relocation once dragged past `escapeThresholdInPixels`.

> [!NOTE]
> **Unified Internal Engine (v0.8.0)**:
> Internally, `Reorder`, `Relocate`, and `ReorderAndRelocate` are served by a
> single unified `SpatialMovementGesturePlugin`, eliminating duplicate
> drop-target and slot-shift logic while keeping the public behavior types clean
> and orthogonal.

### 4.2. Drop Target Registry & Slot-Level Insertion
`DropTargetRegistry` is a spatial lookup registry that maps global screen
coordinates to queue bounds and slot gaps:

```mermaid
sequenceDiagram
    autonumber
    actor User as User Pointer
    participant Card as DraggableCard
    participant Reg as DropTargetRegistry
    participant HomeQ as Home Queue (topRight)
    participant TargetQ as Target Queue (bottomRight)

    User->>Card: Drag across screen
    Card->>Reg: hitTest(pointerPosition)
    Reg-->>Card: Target hit: QueuePosition.bottomRight (Slot 2)
    Card->>TargetQ: notifyHoverSlot(index: 2)
    TargetQ->>TargetQ: Freeze timers & open slot preview gap
    User->>Card: PointerUp over slot 2
    Card->>HomeQ: removeCard(notificationId)
    Card->>TargetQ: insertCard(notificationId, at: 2)
    TargetQ->>TargetQ: Resume timers & re-layout
```

### 4.3. Error Recovery & Invalid Drops
If a card is dragged toward an unauthorized destination or released over dead
space, the gesture FSM transitions to `SnappingBack`. A curved spring animation
restores the card to its original home slot and resumes its timer smoothly.

---

## 5. Card Actions & Retention (`Pin`, `Snooze`, Actions)

Retention actions prevent notifications from expiring or temporarily park them
for later review.

### 5.1. Legacy Edge-Drag Removal (v0.8.0)
In early iterations, FNQ explored triggering retention via full-screen edge-drag
behaviors (`Pin()`, `Snooze()`, `CustomAction()`). Those full-card drag intents
were removed in `v0.8.0` to eliminate gesture collisions with directional
dismissal (`Dismiss`) and spatial dragging (`Reorder` / `Relocate`).

### 5.2. Card Actions, Context Menu & Touch Parity
Retention and action triggers live in non-colliding card and controller surfaces:
1. **Desktop & Touch Context Menu**:
   Secondary-click, `Shift + F10` / Menu key, and non-mouse (touch/stylus)
   long-press (enabled automatically when `longPressDragBehavior` resolves to
   `Disabled`) open the card context menu, mirroring `Pin` (including custom
   `label`/`unpinLabel`/`icon` and `onPressed`), `Snooze` (including preset
   duration entries), `Button`, and `Reply` (which opens the inline reply
   composer). When a `longPressDragBehavior` (`Reorder`, `Relocate`,
   `ReorderAndRelocate`, `Dismiss`) is active, long-press remains reserved for
   the drag recognizer; primary mouse holds do not trigger the menu.
2. **Programmatic Controller & Shortcuts**:
   `controller.pinById()`, `controller.snoozeById()`, plus keyboard shortcuts
   (`P` toggles pin and triggers `Pin.onPressed`; `S` snoozes or opens inline
   presets).
3. **Sealed Card Actions (`Button`, `Pin`, `Snooze`, `Reply`)**:
   Footer action buttons, inline snooze presets, and inline reply composer
   integrated with `NotificationChannel.defaultActions` cascade.
