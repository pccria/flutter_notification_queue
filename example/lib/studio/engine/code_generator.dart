import 'package:flutter/material.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';

import '../bloc/notification_bloc.dart';
import '../models/channel_setup.dart';
import '../models/queue_setup.dart';
import '../models/studio_setup.dart';

/// What scope of Dart code to generate.
enum CodeSnippetScope {
  /// Complete controller, scope, channels, and dispatch setup.
  fullSetup('Full Setup', Icons.settings_suggest_outlined),

  /// Multi-tenant or embedded setup with local overlay containment.
  scopedOverlay('Scoped Overlay', Icons.layers_outlined),

  /// Just the `controller.show(AppNotification(...))` dispatch statement.
  dispatchOnly('Dispatch Only', Icons.bolt_rounded),

  /// Just the `NotificationChannel` map configuration.
  channelsOnly('Channels', Icons.tune_rounded),

  /// Just the `NotificationQueue` baseline definitions.
  queuesOnly('Queues', Icons.view_quilt_outlined);

  const CodeSnippetScope(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Generates a copy-pasteable Dart code snippet from the current
/// [StudioSetup] and [NotificationDraft].
String generateCode({
  required final StudioSetup setup,
  required final NotificationDraft draft,
  final CodeSnippetScope scope = CodeSnippetScope.fullSetup,
}) {
  final buf = StringBuffer();

  switch (scope) {
    case CodeSnippetScope.dispatchOnly:
      _writeDispatch(buf, draft);
      break;

    case CodeSnippetScope.channelsOnly:
      buf
        ..writeln('// Channel Configurations')
        ..writeln('final channels = <NotificationChannel>{');
      for (final channel in setup.channels.values) {
        _writeChannel(buf, channel);
      }
      buf.writeln('};');
      break;

    case CodeSnippetScope.queuesOnly:
      buf
        ..writeln('// Queue Baseline Configurations')
        ..writeln('final queues = <NotificationQueue>{');
      for (final entry in setup.queues.entries) {
        _writeQueue(buf, entry.key, entry.value);
      }
      buf.writeln('};');
      break;

    case CodeSnippetScope.fullSetup:
      buf
        ..writeln(
          '// NFQ Studio — Generated Code (v${NotificationController.version})\n',
        )
        ..writeln('final controller = NotificationController(')
        ..writeln('  queues: {');

      for (final entry in setup.queues.entries) {
        _writeQueue(buf, entry.key, entry.value);
      }

      buf
        ..writeln('  },')
        ..writeln('  channels: {');

      for (final channel in setup.channels.values) {
        _writeChannel(buf, channel);
      }

      buf.writeln('  },');

      if (setup.maxHistoryEntries != 0) {
        buf.writeln('  maxHistoryEntries: ${setup.maxHistoryEntries},');
      }

      buf
        ..writeln(');')
        ..writeln()
        ..writeln('// 1. Attach NotificationScope to your widget tree:')
        ..writeln('// Root overlay (Standard):')
        ..writeln('// MaterialApp(')
        ..writeln('//   builder: (context, child) => NotificationScope(')
        ..writeln('//     controller: controller,')
        ..writeln('//     child: child!,')
        ..writeln('//   ),')
        ..writeln('// );')
        ..writeln('//')
        ..writeln(
          '// Scoped / Embedded overlay (Multi-Tenant or Split-Screen):',
        )
        ..writeln('// NotificationScope(')
        ..writeln('//   controller: controller,')
        ..writeln('//   useRootOverlay: false,')
        ..writeln('//   child: localWorkspaceWidget,')
        ..writeln('// );')
        ..writeln()
        ..writeln('// 2. Dispatch a notification:');

      _writeDispatch(buf, draft);
      break;

    case CodeSnippetScope.scopedOverlay:
      buf
        ..writeln(
          '// NFQ Studio — Scoped / Embedded Overlay Setup '
          '(v${NotificationController.version})\n',
        )
        ..writeln(
          '// Confines notifications strictly to a local container sub-tree.',
        )
        ..writeln(
          '// Ideal for multi-tenant split-screens, dashboards, or previews.',
        )
        ..writeln(
          'Widget buildScopedContainer(final BuildContext context) => '
          'SizedBox(',
        )
        ..writeln('      width: 480,')
        ..writeln('      height: 720,')
        ..writeln('      child: Stack(')
        ..writeln('        children: [')
        ..writeln('          // Underlying workspace UI')
        ..writeln('          const Center(child: Text("Workspace View")),')
        ..writeln()
        ..writeln('          // Localized Notification Overlay')
        ..writeln('          NotificationScope(')
        ..writeln('            controller: controller,')
        ..writeln(
          '            useRootOverlay: false, // Local containment',
        )
        ..writeln('            child: const SizedBox.expand(),')
        ..writeln('          ),')
        ..writeln('        ],')
        ..writeln('      ),')
        ..writeln('    );');
      break;
  }

  return buf.toString();
}

String _escapeSingleQuoted(final String raw) => raw
    .replaceAll(r'\', r'\\')
    .replaceAll("'", r"\'")
    .replaceAll(r'$', r'\$')
    .replaceAll('\n', r'\n');

void _writeDispatch(final StringBuffer buf, final NotificationDraft draft) {
  buf
    ..writeln('controller.show(')
    ..writeln('  AppNotification(')
    ..writeln("    title: '${_escapeSingleQuoted(draft.title)}',")
    ..writeln("    message: '${_escapeSingleQuoted(draft.message)}',")
    ..writeln("    channelName: '${_escapeSingleQuoted(draft.channelName)}',");

  if (draft.priority != null) {
    buf.writeln(
      '    priority: NotificationPriority.${draft.priority!.name},',
    );
  }

  if (draft.permanent) {
    buf.writeln('    permanent: true,');
  }

  if (draft.accentColorOverride != null) {
    final hex = draft.accentColorOverride!
        .toARGB32()
        .toRadixString(16)
        .padLeft(8, '0')
        .toUpperCase();
    buf.writeln('    accentColor: const Color(0x$hex),');
  }

  switch (draft.actionStyle) {
    case NotificationActionStyle.none:
      break;
    case NotificationActionStyle.suppressed:
      buf.writeln('    actions: const [],');
    case NotificationActionStyle.button:
      buf
        ..writeln('    actions: [')
        ..writeln('      Button(')
        ..writeln(
          "        label: '${_escapeSingleQuoted(draft.actionLabel)}',",
        );
      if (draft.actionEmphasis != NotificationActionEmphasis.standard) {
        buf.writeln(
          '        emphasis: '
          'NotificationActionEmphasis.${draft.actionEmphasis.name},',
        );
      }
      if (!draft.dismissOnPressed) {
        buf.writeln('        dismissOnPressed: false,');
      }
      buf
        ..writeln('        onPressed: () {},')
        ..writeln('      ),')
        ..writeln('    ],');
    case NotificationActionStyle.pin:
      buf.writeln('    actions: const [Pin()],');
    case NotificationActionStyle.snooze:
      buf
        ..writeln('    actions: const [')
        ..writeln('      Snooze(')
        ..writeln(
          '        duration: '
          'Duration(seconds: ${draft.snoozeDurationSeconds}),',
        )
        ..writeln('      ),')
        ..writeln('    ],');
    case NotificationActionStyle.snoozePresets:
      buf
        ..writeln('    actions: const [')
        ..writeln('      Snooze.presets([')
        ..writeln('        Duration(seconds: 5),')
        ..writeln('        Duration(minutes: 5),')
        ..writeln('        Duration(minutes: 15),')
        ..writeln('      ]),')
        ..writeln('    ],');
    case NotificationActionStyle.reply:
      buf
        ..writeln('    actions: [')
        ..writeln('      Reply(onSubmitted: (final text) {}),')
        ..writeln('    ],');
    case NotificationActionStyle.multiAction:
      buf
        ..writeln('    actions: [')
        ..writeln('      Reply(onSubmitted: (final text) {}),')
        ..writeln('      const Snooze.presets([')
        ..writeln('        Duration(seconds: 5),')
        ..writeln('        Duration(minutes: 5),')
        ..writeln('        Duration(minutes: 15),')
        ..writeln('      ]),')
        ..writeln('      const Pin(),')
        ..writeln('    ],');
    case NotificationActionStyle.onTap:
      buf
        ..writeln('    tapBehavior: TapToAct(')
        ..writeln('      onTap: () {},')
        ..writeln('    ),');
  }

  if (draft.dismissSeconds != null) {
    buf.writeln(
      '    dismissDuration: '
      'const Duration(seconds: ${draft.dismissSeconds}),',
    );
  }

  buf.writeln('  ),');

  if (draft.positionOverride != null) {
    buf.writeln(
      '  targetPosition: QueuePosition.${draft.positionOverride!.name},',
    );
  }

  buf
    ..writeln(');')
    ..writeln();
}

void _writeQueue(
  final StringBuffer buf,
  final QueuePosition position,
  final QueueSetup q,
) {
  buf
    ..writeln('    NotificationQueue(')
    ..writeln('      position: QueuePosition.${position.name},')
    ..writeln(
      '      style: ${_styleSnippet(q)},',
    )
    ..writeln(
      '      transition: ${_transitionSnippet(q.transitionType)},',
    )
    ..writeln('      maxStackSize: ${q.maxStackSize},')
    ..writeln('      spacing: ${q.spacing},');

  if (q.maxWidth != null) {
    buf.writeln('      maxWidth: ${q.maxWidth},');
  }

  buf
    ..writeln(
      '      dragBehavior: ${_behaviorSnippet(q.dragBehaviorType, q, true)},',
    )
    ..writeln(
      '      longPressDragBehavior: '
      '${_behaviorSnippet(q.longPressBehaviorType, q, false)},',
    )
    ..writeln(
      '      closeButtonBehavior: '
      '${_closeButtonSnippet(q.closeButtonBehaviorType)},',
    );

  if (q.tapBehaviorType != TapToDismiss) {
    buf.writeln(
      '      tapBehavior: ${_tapBehaviorSnippet(q.tapBehaviorType)},',
    );
  }

  buf.writeln(
    '      margin: const EdgeInsets.symmetric(\n'
    '        vertical: ${q.verticalMargin},\n'
    '        horizontal: ${q.horizontalMargin},\n'
    '      ),',
  );

  if (q.groupingEnabled) {
    final countSnippet = switch (q.groupingCountType) {
      GroupCountType.hiddenCount =>
        (q.groupingCountMaxCount == 9 && q.groupingCountIncludePending)
            ? 'const HiddenCount()'
            : 'const HiddenCount(\n'
                '          maxCount: ${q.groupingCountMaxCount},\n'
                '          includePending: ${q.groupingCountIncludePending},\n'
                '        )',
      GroupCountType.totalCount =>
        (q.groupingCountMaxCount == 9 && q.groupingCountIncludePending)
            ? 'const TotalCount()'
            : 'const TotalCount(\n'
                '          maxCount: ${q.groupingCountMaxCount},\n'
                '          includePending: ${q.groupingCountIncludePending},\n'
                '        )',
      GroupCountType.noCount => 'const NoCount()',
    };

    buf
      ..writeln('      groupingBehavior: QueueGroupingBehavior(')
      ..writeln('        enabled: true,');
    if (q.groupingThreshold != 2) {
      buf.writeln('        maxBeforeGrouping: ${q.groupingThreshold},');
    }
    if (q.groupingMaxLayers != 2) {
      buf.writeln('        maxStackedLayers: ${q.groupingMaxLayers},');
    }
    if (q.groupingSwipeDismiss) {
      buf.writeln('        enableGroupSwipeDismiss: true,');
    }
    buf
      ..writeln('        countBehavior: $countSnippet,')
      ..writeln('      ),');
  }

  buf.writeln('    ),');
}

void _writeChannel(final StringBuffer buf, final ChannelSetup c) {
  buf
    ..writeln('    NotificationChannel(')
    ..writeln("      name: '${_escapeSingleQuoted(c.name)}',");
  if (c.description != null) {
    buf.writeln(
      "      description: '${_escapeSingleQuoted(c.description!)}',",
    );
  }

  final theme = c.theme ??
      (c.color != null
          ? NotificationThemeData(
              color: c.color,
            )
          : null);
  if (theme != null) {
    _writeThemeSnippet(buf, theme, indent: '    ');
  }

  if (c.position != null) {
    buf.writeln(
      '      position: QueuePosition.${c.position!.name},',
    );
  }
  if (c.dismissSeconds != null) {
    buf.writeln(
      '      defaultDismissDuration: '
      'const Duration(seconds: ${c.dismissSeconds}),',
    );
  }
  if (c.iconPreset != ChannelIconPreset.none) {
    final iconName = switch (c.iconPreset) {
      ChannelIconPreset.info => 'info',
      ChannelIconPreset.success => 'check_circle',
      ChannelIconPreset.warning => 'warning',
      ChannelIconPreset.error => 'error',
      ChannelIconPreset.notification => 'notifications',
      ChannelIconPreset.none => '',
    };
    buf.writeln('      defaultIcon: const Icon(Icons.$iconName),');
  }
  switch (c.actionsPreset) {
    case ChannelActionsPreset.none:
      break;
    case ChannelActionsPreset.pin:
      buf.writeln('      defaultActions: const [Pin()],');
    case ChannelActionsPreset.snoozePresets:
      buf
        ..writeln('      defaultActions: const [')
        ..writeln('        Snooze.presets([')
        ..writeln('          Duration(seconds: 5),')
        ..writeln('          Duration(minutes: 5),')
        ..writeln('          Duration(minutes: 15),')
        ..writeln('        ]),')
        ..writeln('      ],');
    case ChannelActionsPreset.acknowledge:
      buf
        ..writeln('      defaultActions: [')
        ..writeln('        Button(')
        ..writeln("          label: 'OK',")
        ..writeln('          onPressed: () {},')
        ..writeln('        ),')
        ..writeln('      ],');
    case ChannelActionsPreset.reply:
      buf
        ..writeln('      defaultActions: [')
        ..writeln('        Reply(onSubmitted: (final text) {}),')
        ..writeln('      ],');
  }
  // Only emit `enabled: false` — omitting it implies true (the default).
  if (!c.enabled) {
    buf.writeln('      enabled: false,');
  }
  buf.writeln('    ),');
}

String _styleClassName(final Type t) => switch (t) {
      == FilledQueueStyle => 'FilledQueueStyle',
      == FlatQueueStyle => 'FlatQueueStyle',
      == OutlinedQueueStyle => 'OutlinedQueueStyle',
      _ => t.toString(),
    };

String _styleSnippet(final QueueSetup q) {
  final buf = StringBuffer('${_styleClassName(q.styleType)}(\n')
    ..writeln('        opacity: ${q.opacity},')
    ..writeln('        elevation: ${q.elevation},')
    ..writeln(
      '        borderRadius: BorderRadius.circular(${q.borderRadius}),',
    );
  if (q.padding != null) {
    buf.writeln('        padding: const EdgeInsets.all(${q.padding}),');
  }
  if (q.borderWidth != null) {
    buf.writeln('        borderWidth: ${q.borderWidth},');
  }
  buf.write('      )');
  return buf.toString();
}

String _transitionSnippet(final Type t) => switch (t) {
      == SlideTransitionStrategy => 'const SlideTransitionStrategy()',
      == FadeTransitionStrategy => 'const FadeTransitionStrategy()',
      == ScaleTransitionStrategy => 'const ScaleTransitionStrategy()',
      _ => 'const $t()',
    };

String _behaviorSnippet(final Type t, final QueueSetup q, final bool isDrag) {
  if (t == Dismiss) {
    final egress = isDrag ? q.dragDismissEgress : q.longPressDismissEgress;
    final threshold =
        isDrag ? q.dragDismissThreshold : q.longPressDismissThreshold;
    final velocity = isDrag ? q.dragEscapeVelocity : q.longPressEscapeVelocity;

    final args = <String>[];
    if (egress != DismissEgressOption.horizontal) {
      args.add('egress: const DismissEgress.${egress.name}()');
    }
    if ((threshold - 0.40).abs() > 0.001) {
      args.add('dismissThreshold: ${threshold.toStringAsFixed(2)}');
    }
    if ((velocity - 600.0).abs() > 0.1) {
      args.add('escapeVelocity: ${velocity.toStringAsFixed(1)}');
    }
    final tilt =
        isDrag ? q.dragDismissEnableTilt : q.longPressDismissEnableTilt;
    final underlay =
        isDrag ? q.dragDismissShowUnderlay : q.longPressDismissShowUnderlay;
    if (!tilt) {
      args.add('enableTilt: false');
    }
    if (!underlay) {
      args.add('showUnderlay: false');
    }

    if (args.isEmpty) {
      return 'const Dismiss()';
    }
    return 'const Dismiss(${args.join(', ')})';
  }
  if (t == Relocate) {
    if (q.relocateTargets.isEmpty) {
      return 'Relocate.to({}) // ERROR: Relocation targets must not be empty!';
    }
    final targets = q.relocateTargets
        .map((final p) => 'QueuePosition.${p.name}')
        .join(', ');
    return q.relocatePermanent
        ? 'Relocate.to({$targets}, permanent: true)'
        : 'Relocate.to({$targets})';
  }
  if (t == ReorderAndRelocate) {
    if (q.relocateTargets.isEmpty) {
      return 'ReorderAndRelocate.to(positions: {}) '
          '// ERROR: Relocation targets must not be empty!';
    }
    final targets = q.relocateTargets
        .map((final p) => 'QueuePosition.${p.name}')
        .join(', ');
    final permanentParam =
        q.relocatePermanent ? '        permanent: true,\n' : '';
    return 'ReorderAndRelocate.to(\n'
        '        positions: {$targets},\n'
        '$permanentParam'
        '      )';
  }
  if (t == Reorder) {
    return 'const Reorder()';
  }
  return 'const Disabled()';
}

String _closeButtonSnippet(final Type t) => switch (t) {
      == AlwaysVisible => 'const AlwaysVisible()',
      == VisibleOnHover => 'const VisibleOnHover()',
      == Hidden => 'const Hidden()',
      _ => 'const $t()',
    };

String _tapBehaviorSnippet(final Type t) => switch (t) {
      == TapToExpand => 'const TapToExpand()',
      == TapToAct => 'TapToAct(onTap: () {})',
      == TapDisabled => 'const TapDisabled()',
      _ => 'const TapToDismiss()',
    };

String _colorHex(final Color color) =>
    '0x${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

void _writeThemeSnippet(
  final StringBuffer buf,
  final NotificationThemeData theme, {
  required final String indent,
}) {
  buf.writeln('$indent  theme: const NotificationThemeData(');
  final color = theme.color;
  if (color != null) {
    buf.writeln('$indent    color: Color(${_colorHex(color)}),');
  }
  buf.writeln('$indent  ),');
}
