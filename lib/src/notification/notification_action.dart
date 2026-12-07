import 'package:flutter/material.dart';

/// Visual emphasis level rendered by interactive notification action controls.
enum NotificationActionEmphasis {
  /// Standard neutral action button.
  standard,

  /// High-emphasis primary call to action.
  primary,

  /// Destructive or irreversible action highlight (e.g. Delete, Revoke).
  destructive,
}

/// Sealed base class for interactive actions attached to a notification card.
///
/// Recommended card footer density: keep cards to **1–3** actions for compact
/// wrapping without excessive vertical expansion.
///
/// Subtypes:
/// - [Button] — executes a callback when pressed.
/// - [Pin] — toggles pinned retention in-place (`Pin` ↔ `Unpin`).
/// - [Snooze] — snoozes immediately for [Snooze.duration] or reveals inline
///   [Snooze.presets] chips while pausing the card timer.
/// - [Reply] — expands an inline text composer inside the footer while pausing
///   the card timer.
@immutable
sealed class NotificationAction {
  /// Base constructor for [NotificationAction] variants.
  const NotificationAction({
    this.label,
    this.icon,
    this.emphasis = NotificationActionEmphasis.standard,
    this.focusNode,
  });

  /// Display label text, or `null` when a variant uses a dynamic default.
  final String? label;

  /// Optional leading icon displayed next to [label].
  final Widget? icon;

  /// Visual emphasis weight applied to this action control.
  final NotificationActionEmphasis emphasis;

  /// Optional [FocusNode] for keyboard focus traversal.
  ///
  /// Avoid assigning a non-null [FocusNode] inside shared
  /// `NotificationChannel.defaultActions`: a [FocusNode] can only attach to one
  /// mounted control at a time, so concurrent cards fall back to an internal
  /// node if an instance is already in use.
  final FocusNode? focusNode;
}

/// Callback action button displayed in the notification footer.
final class Button extends NotificationAction {
  /// Creates a button action that invokes [onPressed].
  ///
  /// When [dismissOnPressed] is `true` (the default), the notification is
  /// automatically dismissed after [onPressed] returns. Set to `false` for
  /// non-destructive utilities like Copy or Retry.
  const Button({
    required String super.label,
    required this.onPressed,
    super.icon,
    this.dismissOnPressed = true,
    super.emphasis = NotificationActionEmphasis.standard,
    super.focusNode,
  });

  @override
  String get label => super.label!;

  /// Callback invoked when the button is activated.
  final VoidCallback onPressed;

  /// Whether triggering this action automatically dismisses the notification.
  final bool dismissOnPressed;
}

/// Retention toggle action that pins or unpins the notification in-place.
final class Pin extends NotificationAction {
  /// Creates a pin retention toggle action.
  ///
  /// Defaults to `'Pin'` when unpinned and `'Unpin'` when pinned unless
  /// [label] / [unpinLabel] are explicitly provided. Pinning never dismisses
  /// the notification.
  const Pin({
    super.label,
    this.unpinLabel,
    this.onPressed,
    super.icon,
    super.emphasis = NotificationActionEmphasis.standard,
    super.focusNode,
  });

  /// Optional custom label shown when the notification is already pinned.
  final String? unpinLabel;

  /// Optional callback invoked after toggling the pin state.
  final VoidCallback? onPressed;
}

/// Retention action that temporarily hides and re-queues a notification.
final class Snooze extends NotificationAction {
  /// Creates a fixed-duration or fallback snooze retention action.
  ///
  /// Tapping snoozes immediately for [duration] (falling back to the
  /// notification/channel duration or 10 s when `null`).
  ///
  /// To display selectable inline preset duration chips instead, use
  /// [Snooze.presets].
  const Snooze({
    this.duration,
    this.onSnoozed,
    super.label,
    super.icon,
    super.emphasis = NotificationActionEmphasis.standard,
    super.focusNode,
  }) : presets = const [];

  /// Creates a snooze retention action offering selectable inline [presets].
  ///
  /// Tapping replaces the footer action row inline with preset duration chips
  /// and pauses the dismiss timer until a duration is selected or cancelled.
  /// Recommended cardinality is **2–4** presets so chips fit cleanly inside
  /// the footer and default context menu.
  const Snooze.presets(
    this.presets, {
    this.onSnoozed,
    super.label,
    super.icon,
    super.emphasis = NotificationActionEmphasis.standard,
    super.focusNode,
  })  : duration = null,
        assert(
          !identical(presets, const <Duration>[]),
          'Snooze.presets requires a non-empty list of durations.',
        );

  /// Fixed snooze duration used when [presets] is empty.
  final Duration? duration;

  /// Candidate snooze durations displayed inline when constructed with
  /// [Snooze.presets].
  final List<Duration> presets;

  /// Optional callback notified with the chosen snooze duration.
  final void Function(Duration chosen)? onSnoozed;
}

/// Inline text reply action that opens a compact composer in the card footer.
final class Reply extends NotificationAction {
  /// Creates an inline reply action.
  ///
  /// Tapping replaces the footer action row with a focused text input field
  /// while pausing the dismiss timer. Submitting invokes [onSubmitted]
  /// and dismisses the notification when [dismissOnSubmit] is `true`.
  const Reply({
    required this.onSubmitted,
    String super.label = 'Reply',
    this.hintText = 'Type a reply...',
    this.sendLabel = 'Send',
    this.dismissOnSubmit = true,
    super.icon,
    super.emphasis = NotificationActionEmphasis.standard,
    super.focusNode,
  });

  @override
  String get label => super.label!;

  /// Callback invoked with the trimmed reply message on submission.
  final void Function(String text) onSubmitted;

  /// Placeholder hint displayed inside the inline reply input field.
  final String hintText;

  /// Tooltip / accessible label for the send button.
  final String sendLabel;

  /// Whether submitting a reply dismisses the notification automatically.
  final bool dismissOnSubmit;
}
