# Migration Guide: Upgrading to v0.8.0

This guide covers the breaking changes, API cleanups, and recommended upgrade
paths moving from **v0.7.x** to **v0.8.0**.

---

## 📋 Summary of Breaking Changes

| Removed / Changed in v0.8.0 | Replacement / Migration Path |
|---|---|
| `DismissZone` enum & `Dismiss(zones: ...)` | Removed after `v0.7.0` deprecation. Use `Dismiss(egress: ...)` with `DismissEgress.horizontal()`, `DismissEgress.outward()`, or `DismissEgress.any()`. |
| `DismissEgress.natural()` & `DismissEgress.cross()` | Collapsed into `DismissEgress.outward()` (adjacent display edge(s)) and `DismissEgress.any()` (all directions). |
| Edge-drag `Pin`, `Snooze`, `CustomAction` (`QueueNotificationBehavior`) | Removed. Use `Button`, `Pin`, `Snooze`, and `Reply` (`NotificationAction`) in `AppNotification.actions` / `NotificationChannel.defaultActions`, `controller.pin()` / `controller.snooze()`, or context menus. |
| `AppNotification.action` (single action) | Replaced with `List<NotificationAction>? actions` (cascades from `NotificationChannel.defaultActions` when `null`; pass `const []` to suppress). |
| `NotificationAction.button(...)` / `.dismiss(...)` factories | Replaced by sealed subtypes `Button`, `Pin`, `Snooze`, and `Reply`. |
| `AppNotification.builder` / `NotificationWidget.builder` / `NotificationBuilder` | Removed no-op builder hook. Render structured cards via `title`, `message`, `icon`, `NotificationThemeData`, `NotificationAction`s, and `contextMenuBuilder`. |
| `NotificationCustomActionTriggered` / `QueueCoordinator.triggerCustomAction` | Removed unused custom drag event hook. Handle button presses directly inside `Button(onPressed: ...)` or `Reply(onSubmitted: ...)`. |
| `NotificationChannel.vibrate` | Now wired to `HapticFeedback.vibrate()` when a notification activates; defaults to `false` across all built-in channel factories. |

---

## 1. Updating `Dismiss` & `DismissEgress`

If you still referenced deprecated `Dismiss(zones: ...)`, `DismissEgress.natural()`,
or `DismissEgress.cross()`, switch to the three orthogonal egress policies:

```dart
// Swipe left/right (default)
const Dismiss(egress: DismissEgress.horizontal())

// Push toward the screen edge(s) adjacent to the queue anchor
const Dismiss(egress: DismissEgress.outward())

// Swipe in any 360-degree direction
const Dismiss(egress: DismissEgress.any())
```

---

## 2. Migrating Card Actions (`NotificationAction`)

Replace single `AppNotification(action: ...)` fields and legacy edge-drag
intents with `List<NotificationAction>` on notifications or channels:

```dart
const NotificationChannel(
  name: 'alerts',
  position: QueuePosition.topRight,
  defaultActions: [
    Pin(),
    Snooze.presets([Duration(minutes: 5), Duration(minutes: 15)]),
  ],
);

controller.show(
  AppNotification(
    title: 'Build Failed',
    message: 'CI job #412 exited with code 1.',
    channelName: 'alerts',
    actions: [
      Button(
        label: 'Retry',
        emphasis: NotificationActionEmphasis.primary,
        onPressed: retryBuild,
      ),
      Reply(onSubmitted: postComment),
      const Pin(),
    ],
  ),
);
```

Note on `Snooze`: use `const Snooze({duration: ...})` for fixed-duration
snoozing or `const Snooze.presets([...])` for inline preset duration chips.

---

## 3. Touch & Keyboard Access to Card Actions

- On touchscreens, long-pressing a card opens the built-in context menu
  automatically whenever `longPressDragBehavior` resolves to `Disabled`.
- Default context menus and `Semantics.customSemanticsActions` now mirror
  `Reply` (opening the inline reply field), `Snooze.presets`, and `Pin.onPressed`.
- If you previously opted into `NotificationChannel(vibrate: true)` (or relied on
  implicit vibration on default factories), pass `vibrate: true` explicitly as
  all channel constructors now default to `vibrate: false`.
