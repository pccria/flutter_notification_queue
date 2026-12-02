import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';

import '../bloc/notification_bloc.dart';
import '../bloc/setup_bloc.dart';
import '../bloc/studio_bloc.dart';
import '../models/virtual_window_data.dart';

/// A persistent, tactile quick-action toolbar that allows developers to
/// fire the current draft, quick presets, bursts, or clear the stage
/// from anywhere in NFQ Studio without scrolling.
class QuickFireCockpit extends StatefulWidget {
  const QuickFireCockpit({super.key});

  @override
  State<QuickFireCockpit> createState() => _QuickFireCockpitState();

  static void _showShortcutsDialog(final BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMac = defaultTargetPlatform == TargetPlatform.macOS;
    final focusKey = isMac ? '⌥N' : 'Alt+N';
    final mod = isMac ? '⌘' : 'Ctrl+';

    showDialog<void>(
      context: context,
      builder: (final context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.keyboard_outlined, color: colorScheme.primary),
            const SizedBox(width: 10),
            const Text('Keyboard Shortcuts'),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NOTIFICATION CARD SHORTCUTS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                _ShortcutRow(focusKey, 'Focus notification stack (handoff)'),
                const _ShortcutRow(
                  'Tab',
                  'Cycle between card and inner buttons',
                ),
                const _ShortcutRow(
                  'Space',
                  'Activate focused inner button or control',
                ),
                const _ShortcutRow(
                  'Enter',
                  'Trigger action button or card tap behavior',
                ),
                const _ShortcutRow('E', 'Toggle body expansion'),
                const _ShortcutRow('P', 'Toggle pin / unpin notification'),
                const _ShortcutRow('S', 'Snooze notification'),
                const _ShortcutRow(
                  'Escape',
                  'Close inline Snooze or Reply picker',
                ),
                const _ShortcutRow(
                  'Delete / Backspace',
                  'Dismiss focused card',
                ),
                const _ShortcutRow(
                  'Shift+Delete',
                  'Dismiss entire active bundle group',
                ),
                const _ShortcutRow('↑ / ↓', 'Navigate between active cards'),
                const Divider(height: 24),
                Text(
                  'STUDIO SHORTCUTS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 8),
                _ShortcutRow('${mod}Enter', 'Fire draft notification preview'),
                _ShortcutRow('${mod}E', 'Toggle Code Editor panel'),
                _ShortcutRow('${mod}L', 'Toggle Event Log panel'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  static QueuePosition? _resolvePositionForWindow(
    final SetupBloc setupBloc,
    final VirtualWindowData win,
    final String channelName,
  ) {
    final channelPos = win.setup.channels[channelName]?.position;
    if (channelPos != null) {
      return channelPos;
    }
    if (win.id == setupBloc.state.activeWindowId) {
      return setupBloc.state.activeQueuePosition;
    }
    return win.setup.queues.keys.firstOrNull;
  }

  static void _fireQuickPreset(
    final BuildContext context, {
    required final String channelName,
    required final String title,
    required final String message,
    final NotificationPriority? priority,
    final bool permanent = false,
    final String? targetWindowId,
  }) {
    final setupBloc = context.read<SetupBloc>();
    final notification = AppNotification(
      title: title,
      message: message,
      channelName: channelName,
      priority: priority,
      permanent: permanent,
      dismissDuration: permanent ? null : const Duration(seconds: 5),
    );

    if (targetWindowId == 'all') {
      for (final win in setupBloc.state.windows.values) {
        if (win.isMounted && win.controller.isAttached) {
          final targetPosition =
              _resolvePositionForWindow(setupBloc, win, channelName);
          win.controller.tryShow(
            notification,
            targetPosition: targetPosition,
          );
        }
      }
    } else {
      final target = targetWindowId != null
          ? setupBloc.getWindow(targetWindowId)
          : setupBloc.state.activeWindow;
      if (target != null && target.isMounted && target.controller.isAttached) {
        final targetPosition =
            _resolvePositionForWindow(setupBloc, target, channelName);
        target.controller.tryShow(
          notification,
          targetPosition: targetPosition,
        );
      }
    }
  }

  static void _fireBurst(
    final BuildContext context, {
    final String? targetWindowId,
  }) {
    final setupBloc = context.read<SetupBloc>();
    final samples = [
      ('Synchronizing cache...', 'info'),
      ('Validated integrity hashes', 'success'),
      ('Live reload triggered', 'warning'),
    ];

    for (var i = 0; i < samples.length; i++) {
      final sample = samples[i];
      Timer(Duration(milliseconds: i * 160), () {
        final notification = AppNotification(
          title: 'Burst alert #${i + 1}',
          message: sample.$1,
          channelName: sample.$2,
          dismissDuration: const Duration(seconds: 6),
        );
        if (targetWindowId == 'all') {
          for (final win in setupBloc.state.windows.values) {
            if (win.isMounted && win.controller.isAttached) {
              final targetPosition =
                  _resolvePositionForWindow(setupBloc, win, sample.$2);
              win.controller.tryShow(
                notification,
                targetPosition: targetPosition,
              );
            }
          }
        } else {
          final target = targetWindowId != null
              ? setupBloc.getWindow(targetWindowId)
              : setupBloc.state.activeWindow;
          if (target != null &&
              target.isMounted &&
              target.controller.isAttached) {
            final targetPosition =
                _resolvePositionForWindow(setupBloc, target, sample.$2);
            target.controller.tryShow(
              notification,
              targetPosition: targetPosition,
            );
          }
        }
      });
    }
  }

  static void _fireGroupBurst(
    final BuildContext context, {
    final String? targetWindowId,
  }) {
    final setupBloc = context.read<SetupBloc>();
    final messages = [
      'Hey, are you free this afternoon?',
      'Updates on the design sprint ready.',
      'Review moved to Friday!',
      'Let me know if you need the deck.',
    ];

    for (var i = 0; i < messages.length; i++) {
      final msg = messages[i];
      Timer(Duration(milliseconds: i * 160), () {
        final notification = AppNotification(
          title: 'Alice',
          message: msg,
          channelName: 'chat',
          groupKey: 'chat_alice',
          dismissDuration: const Duration(seconds: 30),
        );
        if (targetWindowId == 'all') {
          for (final win in setupBloc.state.windows.values) {
            if (win.isMounted && win.controller.isAttached) {
              final targetPosition =
                  _resolvePositionForWindow(setupBloc, win, 'chat');
              win.controller.tryShow(
                notification,
                targetPosition: targetPosition,
              );
            }
          }
        } else {
          final target = targetWindowId != null
              ? setupBloc.getWindow(targetWindowId)
              : setupBloc.state.activeWindow;
          if (target != null &&
              target.isMounted &&
              target.controller.isAttached) {
            final targetPosition =
                _resolvePositionForWindow(setupBloc, target, 'chat');
            target.controller.tryShow(
              notification,
              targetPosition: targetPosition,
            );
          }
        }
      });
    }
  }

  /// Opens the Quick-Fire Cockpit as an adaptive bottom sheet on mobile
  /// screens.
  static Future<void> showModal(final BuildContext context) =>
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        isScrollControlled: true,
        builder: (final _) => const _QuickFireBottomSheet(),
      );
}

class _QuickFireCockpitState extends State<QuickFireCockpit> {
  String? _targetWindowId;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return BlocBuilder<SetupBloc, SetupState>(
      builder: (final context, final setupState) => Container(
        height: 48,
        decoration: BoxDecoration(
          color: isDark
              ? colorScheme.surface.withValues(alpha: 0.92)
              : colorScheme.surface,
          border: Border(
            bottom: BorderSide(
              color: colorScheme.onSurface.withValues(alpha: 0.08),
            ),
          ),
        ),
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          children: [
            // ── Primary Action: Fire Draft ──
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: colorScheme.onPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 2,
              ),
              icon: const Icon(Icons.bolt_rounded, size: 16),
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'FIRE DRAFT',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.onPrimary.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      defaultTargetPlatform == TargetPlatform.macOS
                          ? '⌘↵'
                          : 'Ctrl+↵',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              onPressed: () => context.read<NotificationBloc>().add(
                    FirePreview(targetWindowId: _targetWindowId),
                  ),
            ),
            const SizedBox(width: 8),

            // ── Target Selector Handle (when multiple windows present) ──
            if (setupState.windows.length > 1) ...[
              _WindowTargetSelector(
                targetWindowId: _targetWindowId,
                activeWindowId: setupState.activeWindowId,
                windows: setupState.windows,
                onSelected: (final target) {
                  setState(() {
                    _targetWindowId = target;
                  });
                  if (target != null && target != 'all') {
                    context.read<SetupBloc>().add(SelectActiveWindow(target));
                  }
                },
              ),
              const SizedBox(width: 8),
            ],

            VerticalDivider(
              width: 1,
              indent: 4,
              endIndent: 4,
              color: colorScheme.onSurface.withValues(alpha: 0.12),
            ),
            const SizedBox(width: 10),

            // ── Quick Presets ──
            _CockpitChip(
              label: 'Info',
              icon: Icons.info_outline,
              keycap: '1',
              accentColor: const Color(0xFF51B4F9),
              onTap: () => QuickFireCockpit._fireQuickPreset(
                context,
                channelName: 'info',
                title: 'System Information',
                message: 'Background synchronization completed cleanly.',
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 6),
            _CockpitChip(
              label: 'Success',
              icon: Icons.check_circle_outline,
              keycap: '2',
              accentColor: const Color(0xFF2D7512),
              onTap: () => QuickFireCockpit._fireQuickPreset(
                context,
                channelName: 'success',
                title: 'Payment Confirmed',
                message: 'Invoice #1084 settled for \$140.00.',
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 6),
            _CockpitChip(
              label: 'Warning',
              icon: Icons.warning_amber_rounded,
              keycap: '3',
              accentColor: const Color(0xFFC97725),
              onTap: () => QuickFireCockpit._fireQuickPreset(
                context,
                channelName: 'warning',
                title: 'Storage Warning',
                message: 'Disk volume reached 92% capacity.',
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 6),
            _CockpitChip(
              label: 'Critical',
              icon: Icons.error_outline,
              keycap: '4',
              accentColor: const Color(0xFFD03332),
              onTap: () => QuickFireCockpit._fireQuickPreset(
                context,
                channelName: 'error',
                priority: NotificationPriority.high,
                title: 'Database Outage',
                message: 'Connection pool exhausted on replica 2.',
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 6),
            _CockpitChip(
              label: 'Pinned',
              icon: Icons.push_pin_outlined,
              accentColor: const Color(0xFF8B5CF6),
              onTap: () => QuickFireCockpit._fireQuickPreset(
                context,
                channelName: 'info',
                permanent: true,
                title: 'Update In Progress',
                message:
                    'Applying firmware update 2.4.0. Stays until dismissed.',
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 10),

            VerticalDivider(
              width: 1,
              indent: 4,
              endIndent: 4,
              color: colorScheme.onSurface.withValues(alpha: 0.12),
            ),
            const SizedBox(width: 10),

            // ── Stacking & Stress Test ──
            _CockpitChip(
              label: 'Burst 3x',
              icon: Icons.auto_awesome_motion_rounded,
              keycap: 'B',
              accentColor: const Color(0xFFEC4899),
              onTap: () => QuickFireCockpit._fireBurst(
                context,
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 6),
            _CockpitChip(
              label: 'Group 4x',
              icon: Icons.layers_outlined,
              accentColor: const Color(0xFF0EA5E9),
              onTap: () => QuickFireCockpit._fireGroupBurst(
                context,
                targetWindowId: _targetWindowId,
              ),
            ),
            const SizedBox(width: 6),

            // ── Multi-Window Stage Actions ──
            if (setupState.windows.length == 1) ...[
              _CockpitChip(
                label: '+ Scope B',
                icon: Icons.add_to_photos_outlined,
                accentColor: const Color(0xFF06B6D4),
                onTap: () {
                  context.read<SetupBloc>().add(const AddVirtualWindow());
                  context
                      .read<StudioBloc>()
                      .add(const ToggleSplitView(enabled: true));
                },
              ),
            ] else ...[
              _CockpitChip(
                label: 'Close Scope B',
                icon: Icons.close_fullscreen_rounded,
                accentColor: const Color(0xFFEF4444),
                onTap: () {
                  context
                      .read<SetupBloc>()
                      .add(const RemoveVirtualWindow('win_2'));
                  context
                      .read<StudioBloc>()
                      .add(const ToggleSplitView(enabled: false));
                },
              ),
            ],
            // ── Keyboard Shortcuts Guide ──
            IconButton(
              icon: const Icon(Icons.keyboard_outlined, size: 18),
              tooltip: 'Keyboard shortcuts',
              style: IconButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                side: BorderSide(
                  color: colorScheme.onSurface.withValues(alpha: 0.1),
                ),
              ),
              onPressed: () => QuickFireCockpit._showShortcutsDialog(context),
            ),
            const SizedBox(width: 6),

            // ── Stage Utility: Clear Target / All ──
            IconButton(
              icon: const Icon(Icons.clear_all_rounded, size: 18),
              tooltip: 'Dismiss active notifications',
              style: IconButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                side: BorderSide(
                  color: colorScheme.onSurface.withValues(alpha: 0.1),
                ),
              ),
              onPressed: () {
                final bloc = context.read<SetupBloc>();
                if (_targetWindowId == 'all') {
                  for (final win in bloc.state.windows.values) {
                    win.controller.dismissAll();
                  }
                } else {
                  final win = _targetWindowId != null
                      ? bloc.getWindow(_targetWindowId!)
                      : bloc.state.activeWindow;
                  (win ?? bloc.state.activeWindow).controller.dismissAll();
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickFireBottomSheet extends StatelessWidget {
  const _QuickFireBottomSheet();

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          top: BorderSide(
            color: colorScheme.onSurface.withValues(alpha: 0.12),
          ),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.paddingOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.bolt_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'QUICK FIRE COCKPIT',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: colorScheme.onSurface.withValues(alpha: 0.8),
                ),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Primary: Fire Current Draft
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text(
              'FIRE CURRENT DRAFT',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
              ),
            ),
            onPressed: () {
              Navigator.of(context).pop();
              context.read<NotificationBloc>().add(const FirePreview());
            },
          ),
          const SizedBox(height: 16),
          Text(
            'PRESET SCENARIOS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.4,
              color: colorScheme.onSurface.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(height: 8),
          // Presets Grid
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MobilePresetButton(
                label: 'Info Alert',
                icon: Icons.info_outline,
                color: const Color(0xFF51B4F9),
                onTap: () {
                  Navigator.of(context).pop();
                  QuickFireCockpit._fireQuickPreset(
                    context,
                    channelName: 'info',
                    title: 'System Information',
                    message: 'Background synchronization completed.',
                  );
                },
              ),
              _MobilePresetButton(
                label: 'Success Alert',
                icon: Icons.check_circle_outline,
                color: const Color(0xFF2D7512),
                onTap: () {
                  Navigator.of(context).pop();
                  QuickFireCockpit._fireQuickPreset(
                    context,
                    channelName: 'success',
                    title: 'Payment Confirmed',
                    message: 'Invoice #1084 settled for \$140.00.',
                  );
                },
              ),
              _MobilePresetButton(
                label: 'Storage Warning',
                icon: Icons.warning_amber_rounded,
                color: const Color(0xFFC97725),
                onTap: () {
                  Navigator.of(context).pop();
                  QuickFireCockpit._fireQuickPreset(
                    context,
                    channelName: 'warning',
                    title: 'Storage Warning',
                    message: 'Disk volume reached 92% capacity.',
                  );
                },
              ),
              _MobilePresetButton(
                label: 'Critical Outage',
                icon: Icons.error_outline,
                color: const Color(0xFFD03332),
                onTap: () {
                  Navigator.of(context).pop();
                  QuickFireCockpit._fireQuickPreset(
                    context,
                    channelName: 'error',
                    priority: NotificationPriority.high,
                    title: 'Database Outage',
                    message: 'Connection pool exhausted on replica 2.',
                  );
                },
              ),
              _MobilePresetButton(
                label: 'Pinned Update',
                icon: Icons.push_pin_outlined,
                color: const Color(0xFF8B5CF6),
                onTap: () {
                  Navigator.of(context).pop();
                  QuickFireCockpit._fireQuickPreset(
                    context,
                    channelName: 'info',
                    permanent: true,
                    title: 'Update In Progress',
                    message: 'Firmware update 2.4.0 active.',
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Stress & Utility
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(
                    Icons.auto_awesome_motion_rounded,
                    size: 16,
                  ),
                  label: const Text(
                    'Burst 3x',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    QuickFireCockpit._fireBurst(context);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(
                    Icons.layers_outlined,
                    size: 16,
                  ),
                  label: const Text(
                    'Group 4x',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    QuickFireCockpit._fireGroupBurst(context);
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    foregroundColor: colorScheme.error,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.clear_all_rounded, size: 16),
                  label: const Text(
                    'Dismiss All',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.read<SetupBloc>().controller.dismissAll();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Dual Split Mode Toggle
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              side: BorderSide(
                color: colorScheme.primary.withValues(alpha: 0.45),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.splitscreen_rounded, size: 16),
            label: Text(
              context.watch<StudioBloc>().state.isSplitView
                  ? 'SWITCH TO SINGLE OVERLAY'
                  : 'SWITCH TO DUAL SPLIT OVERLAY',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
            onPressed: () {
              final setupBloc = context.read<SetupBloc>();
              if (setupBloc.state.windows.length == 1) {
                setupBloc.add(const AddVirtualWindow());
              }
              context.read<StudioBloc>().add(const ToggleSplitView());
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
    );
  }
}

class _MobilePresetButton extends StatelessWidget {
  const _MobilePresetButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface.withValues(alpha: 0.9),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CockpitChip extends StatelessWidget {
  const _CockpitChip({
    required this.label,
    required this.icon,
    required this.accentColor,
    required this.onTap,
    this.keycap,
  });

  final String label;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;
  final String? keycap;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colorScheme.onSurface.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: accentColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface.withValues(alpha: 0.82),
              ),
            ),
            if (keycap != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: colorScheme.surface.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: colorScheme.onSurface.withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  keycap!,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
                    color: colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow(this.keys, this.description);

  final String keys;
  final String description;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: colorScheme.onSurface.withValues(alpha: 0.12),
              ),
            ),
            child: Text(
              keys,
              style: TextStyle(
                fontSize: 10,
                fontFamily: 'monospace',
                fontWeight: FontWeight.bold,
                color: colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              description,
              style: TextStyle(
                fontSize: 11,
                color: colorScheme.onSurface.withValues(alpha: 0.8),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WindowTargetSelector extends StatelessWidget {
  const _WindowTargetSelector({
    required this.targetWindowId,
    required this.activeWindowId,
    required this.windows,
    required this.onSelected,
  });

  final String? targetWindowId;
  final String activeWindowId;
  final Map<String, VirtualWindowData> windows;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.of(context).size.width;

    if (screenWidth >= 900) {
      final isWin1 = targetWindowId == 'win_1' ||
          (targetWindowId == null && activeWindowId == 'win_1');
      final isWin2 = targetWindowId == 'win_2' ||
          (targetWindowId == null && activeWindowId == 'win_2');
      final isBoth = targetWindowId == 'all';

      return Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colorScheme.onSurface.withValues(alpha: 0.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Text(
                'Route:',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.4,
                  color: colorScheme.onSurface.withValues(alpha: 0.45),
                ),
              ),
            ),
            _RoutePill(
              label: 'Scope A',
              isSelected: isWin1,
              accentColor: const Color(0xFF6366F1),
              onTap: () => onSelected('win_1'),
            ),
            const SizedBox(width: 3),
            _RoutePill(
              label: 'Scope B',
              isSelected: isWin2,
              accentColor: const Color(0xFF10B981),
              onTap: () => onSelected('win_2'),
            ),
            const SizedBox(width: 3),
            _RoutePill(
              label: 'Both ⚡',
              isSelected: isBoth,
              accentColor: const Color(0xFF8B5CF6),
              onTap: () => onSelected('all'),
            ),
          ],
        ),
      );
    }

    String label;
    if (targetWindowId == null) {
      label = 'Active (${activeWindowId == 'win_1' ? 'Win 1' : 'Win 2'})';
    } else if (targetWindowId == 'all') {
      label = 'Both (1 & 2)';
    } else if (targetWindowId == 'win_1') {
      label = 'Win 1';
    } else {
      label = 'Win 2';
    }

    return PopupMenuButton<String?>(
      tooltip: 'Target Virtual Window',
      initialValue: targetWindowId,
      onSelected: onSelected,
      color: colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: colorScheme.outlineVariant.withValues(alpha: 0.25),
        ),
      ),
      itemBuilder: (final _) => [
        PopupMenuItem<String?>(
          value: null,
          child: Row(
            children: [
              Icon(
                Icons.center_focus_strong_outlined,
                size: 16,
                color: targetWindowId == null
                    ? colorScheme.primary
                    : colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Active Window '
                  '(${activeWindowId == 'win_1' ? 'Win 1' : 'Win 2'})',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: targetWindowId == null
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: targetWindowId == null
                        ? colorScheme.primary
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String?>(
          value: 'win_1',
          child: Row(
            children: [
              Icon(
                Icons.desktop_windows_outlined,
                size: 16,
                color: targetWindowId == 'win_1'
                    ? const Color(0xFF6366F1)
                    : colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Window 1 (Primary)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: targetWindowId == 'win_1'
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: targetWindowId == 'win_1'
                        ? const Color(0xFF6366F1)
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<String?>(
          value: 'win_2',
          child: Row(
            children: [
              Icon(
                Icons.web_asset_outlined,
                size: 16,
                color: targetWindowId == 'win_2'
                    ? const Color(0xFF06B6D4)
                    : colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Window 2 (Secondary)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: targetWindowId == 'win_2'
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: targetWindowId == 'win_2'
                        ? const Color(0xFF06B6D4)
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String?>(
          value: 'all',
          child: Row(
            children: [
              Icon(
                Icons.call_split_rounded,
                size: 16,
                color: targetWindowId == 'all'
                    ? const Color(0xFFEC4899)
                    : colorScheme.onSurface.withValues(alpha: 0.6),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Broadcast to Both (1 & 2)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: targetWindowId == 'all'
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: targetWindowId == 'all'
                        ? const Color(0xFFEC4899)
                        : colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: colorScheme.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: colorScheme.primary.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.filter_none_outlined,
              size: 13,
              color: colorScheme.primary,
            ),
            const SizedBox(width: 5),
            Text(
              'Target: $label',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(width: 3),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 16,
              color: colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoutePill extends StatelessWidget {
  const _RoutePill({
    required this.label,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(final BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.22)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isSelected
                ? accentColor.withValues(alpha: 0.6)
                : Colors.transparent,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.25),
                    blurRadius: 6,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: isSelected
                    ? accentColor
                    : colorScheme.onSurface.withValues(alpha: 0.3),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: isSelected
                    ? accentColor
                    : colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
