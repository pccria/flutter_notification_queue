# ADR-003: Logging Architecture Decoupling & `logd` Modernization

- **Status**: Proposed
- **Date**: 2026-12-08
- **Target Version**: `v0.9.0`

---

## Context

FNQ uses the `logd` package (currently constrained to `logd: ^0.10.6` and
`logd_linters: ^0.1.1`) for internal diagnostic telemetry across
`ConfigurationManager`, `QueueCoordinator`, `QueueRelocationEngine`, and
gesture/card subsystems.

Inspecting `NotificationController`
([notification_controller.dart](
../../lib/src/core/notification_controller.dart#L174-L190)) reveals several
architectural tensions:

1. **Process-Global Side Effects in an Instance Constructor (Axiom I)**:
   - Constructing a `NotificationController` runs `_configureLogger(...)`, which
     calls process-global `Logger.configure('fnq', ...)`.
   - When `captureFlutterErrors: true` is set, it also wraps the
     process-global `FlutterError.onError` callback (without restoration on
     `dispose()`).
   - In multi-tenant setups (e.g. FNQ Studio split workspaces or parallel
     tests), instantiating a second controller can overwrite `'fnq'` global
     logger settings or chain duplicate `FlutterError.onError` wrappers.
2. **Public API Coupling to `logd` Types**:
   - `NotificationController(...)` exposes `LogLevel? logLevel` and
     `List<Handler>? logHandlers` in its constructor signature, coupling FNQ's
     public API directly to `logd`'s handler/formatter model
     (`StructuredFormatter`, `BoxDecorator`,
     `HierarchyDepthPrefixDecorator`, `ConsoleSink`).
3. **Catching Up with `logd` Evolution**:
   - The `logd` and `logd_linters` libraries have continued evolving past
     `0.10.6` / `0.1.1` (`0.10.8+` / `0.2.0+` ecosystem updates). FNQ's logging
     setup has remained static since `v0.7.1` (`E-20`) and needs an intentional
     audit to adopt newer `logd` best practices without leaking global setup
     into controller instances.

---

## Decision

Schedule a dedicated **`LOG-01`** workstream alongside `ADR-001` in `v0.9.0`:

1. **Remove Global Side Effects from `NotificationController` Construction**:
   - Move `Logger.configure('fnq', ...)` and optional `FlutterError.onError`
     bridging out of `NotificationController()` and keep `NotificationScope`
     100% free of logging configuration.
   - Provide a dedicated opt-in diagnostic setup entry point (or scoped
     logger binding) so global logging configuration is explicit and idempotent
     rather than an implicit side effect of instantiating a controller.
2. **Protect Multi-Tenant & Test Isolation**:
   - Guarantee that creating or disposing concurrent controllers (Studio split
     panes, parallel tests) never mutates sibling controllers' log routing or
     leaks global `FlutterError.onError` chains.
3. **Audit & Upgrade to Modern `logd` APIs**:
   - Evaluate and upgrade `logd` and `logd_linters` constraints to the latest
     stable series.
   - Align internal loggers (`fnq`, `fnq.core.*`, `fnq.notification.*`) and
     handler/formatter setup with current `logd` conventions and zero
     `logd_linters` diagnostics.

---

## Consequences

- `NotificationController` stays cleanly focused on notification dispatch and
  lifecycle events without mutating global logging or error hooks.
- Multi-tenant windows and concurrent tests run deterministically with zero
  cross-controller logger interference.
- Upgrading `logd` cleanly in `v0.9.0` avoids breaking `NotificationController`
  constructor compatibility twice (bundling logging API cleanup with the
  `v0.9.0` milestone).
