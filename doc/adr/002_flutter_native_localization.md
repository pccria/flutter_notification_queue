# ADR-002: Flutter-Native Localization & `M-02` Retraction

- **Status**: Accepted
- **Date**: 2026-12-08
- **Target Version**: `v0.9.0` (Retraction executed in `v0.8.1`)

---

## Context

Track 7 (`M-02`) initially prototyped centralized localization in `0.8.1-dev`
via an immutable `NotificationLabels` class on `NotificationController` paired
with `labelsListenable` (`ValueNotifier<NotificationLabels>`) in
`ConfigurationManager`.

Auditing that prototype surfaced three structural flaws:
1. **API Bloat & Wrong Abstraction**: `NotificationLabels` accumulated 33
   constructor fields (22 strings + 11 nullable builders), 7 exported typedefs,
   and 9 formatting helpers, including fragile string-sentinel comparisons
   (`actionLabel == 'Reply'`) to retrofit `0.8.0` `Reply` defaults.
2. **Duplicating Flutter SDK Localization**: Generic copy such as `'Cancel'`
   and `'Dismiss'` / `'Close'` and text directionality already exist in the
   SDK via `MaterialLocalizations.of(context)` and `Directionality.of(context)`.
3. **Symptom-Patching Reactivity**: Because `ConfigurationManager` lacked a
   unified reactive pipeline (`ADR-001`), `M-02` injected a standalone
   `ValueNotifier<NotificationLabels>` plus per-widget `ValueListenableBuilder`s
   into card and group-pill leaves while leaving `RelocationTargets` and
   external-drop halos reading static snapshots.

Keeping this design in `v0.8.1` would freeze an inconsistent, non-idiomatic
localization surface into the pre-`1.0` public API.

---

## Decision

1. **Retract `NotificationLabels` and `labelsListenable` from `v0.8.1`**:
   - Keep `v0.8.1` strictly focused on zero-API-churn stabilization (`M-01`,
     `M-03`, `M-04`, `M-05`) plus safe bugfixes (RTL estimation in
     `QueueA11yAnnouncer` via `Utils.estimateDirectionOfText` and default
     English header `IconButton` tooltips).
2. **Build Idiomatic Flutter Localization in `v0.9.0`** (on top of `ADR-001`):
   - Resolve generic chrome copy (`Cancel`, close tooltips) and directionality
     from `MaterialLocalizations.maybeOf(context)` /
     `Directionality.maybeOf(context)` with English fallbacks when mounted
     outside `MaterialApp`.
   - Introduce a lean `NotificationLocalizations` + `LocalizationsDelegate`
     covering only FNQ-specific domain copy (`Pin`, `Unpin`, `Snooze`, `Reply`,
     duration units, group/relocation semantics), with an optional compact
     override on `NotificationScope` / `NotificationConfig`.
   - Re-evaluate `Reply` defaults (`nullable` vs. sentinel) cleanly as part of
     the `v0.9.0` API pass.

---

## Consequences

- `v0.8.1` ships cleanly with zero bloated localization types or ad-hoc
  `ValueListenableBuilder`s.
- Locale switches under `MaterialApp` automatically rebuild `NotificationScope`
  dependents without custom controller notifiers once `ADR-001` lands in
  `v0.9.0`.
