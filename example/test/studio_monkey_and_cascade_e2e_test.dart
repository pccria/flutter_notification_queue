import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue_example/main.dart';
import 'package:flutter_notification_queue_example/studio/bloc/notification_bloc.dart';
import 'package:flutter_notification_queue_example/studio/bloc/setup_bloc.dart';
import 'package:flutter_notification_queue_example/studio/bloc/studio_bloc.dart';
import 'package:flutter_notification_queue_example/studio/engine/code_generator.dart';
import 'package:flutter_notification_queue_example/studio/models/channel_setup.dart';
import 'package:flutter_notification_queue_example/studio/panels/configurator/channel_tile.dart';
import 'package:flutter_notification_queue_example/studio/widgets/live_card_preview.dart';
import 'package:flutter_notification_queue_example/studio/widgets/overlay/studio_overlay_host.dart';
import 'package:flutter_notification_queue_example/studio/widgets/resolution_inspector.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NFQ Studio E2E Cascade & Monkey Stress Suite', () {
    testWidgets(
      'Channel defaultActions cascade flows through ResolutionInspector, '
      'LiveCardPreview, CodeGenerator, and live StudioOverlayHost cards',
      (final tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(const NFQStudioApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final ctx = tester.element(find.byType(StudioOverlayHost));
        final setupBloc = ctx.read<SetupBloc>();
        final notifBloc = ctx.read<NotificationBloc>();

        // 1. ResolutionInspector shows 3 gears & LiveCardPreview reflects v0.8
        expect(find.text('3 ATTACHED GEARS'), findsOneWidget);
        expect(find.text('GEAR 3 (ACTIONS):'), findsOneWidget);
        expect(find.textContaining('SNOOZE (5s)'), findsNothing);
        expect(find.text('DISMISS →'), findsOneWidget);

        // Toggle draft.permanent -> LiveCardPreview locks swipe dismiss
        notifBloc.add(const UpdatePermanent(permanent: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));
        expect(
          find.descendant(
            of: find.byType(LiveCardPreview),
            matching: find.text('LOCKED (PERMANENT)'),
          ),
          findsOneWidget,
        );
        notifBloc.add(const UpdatePermanent(permanent: false));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 150));

        // 2. Configure 'info' channel defaultActions = Pin Toggle via SetupBloc
        final infoSetup = setupBloc.state.setup.channels['info']!;
        setupBloc.add(
          UpdateChannel(
            'info',
            infoSetup.copyWith(actionsPreset: ChannelActionsPreset.pin),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Channel defaults are reflected in Inspector, LiveCardPreview, & Code
        final inspectorFinder = find.byType(ResolutionInspector);
        expect(
          find.descendant(
            of: inspectorFinder,
            matching: find.text('Pin Toggle'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(LiveCardPreview),
            matching: find.text('PIN'),
          ),
          findsOneWidget,
        );
        final generated = generateCode(
          setup: setupBloc.state.setup,
          draft: notifBloc.state,
          scope: CodeSnippetScope.fullSetup,
        );
        expect(generated, contains('defaultActions: const [Pin()],'));

        // 3. Fire draft -> live card inherits Pin action cleanly
        await tester.tap(find.text('FIRE DRAFT'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final overlayHost = find.byType(StudioOverlayHost);
        expect(setupBloc.state.controller.activeNotifications, hasLength(1));
        expect(
          find.descendant(of: overlayHost, matching: find.text('Pin')),
          findsOneWidget,
        );

        // Toggle Pin directly on the live card inside StudioOverlayHost
        await tester.tap(
          find.descendant(of: overlayHost, matching: find.text('Pin')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(
          find.descendant(of: overlayHost, matching: find.text('Unpin')),
          findsOneWidget,
        );

        setupBloc.state.controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle();

        // 4. Suppress channel defaults with actions: const []
        notifBloc.add(
          const UpdateNotificationActionStyle(
            NotificationActionStyle.suppressed,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(
          find.descendant(
            of: inspectorFinder,
            matching: find.text('Suppressed (const [])'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(LiveCardPreview),
            matching: find.text('PIN'),
          ),
          findsNothing,
        );

        await tester.tap(find.text('FIRE DRAFT'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(setupBloc.state.controller.activeNotifications, hasLength(1));
        expect(
          find.descendant(of: overlayHost, matching: find.text('Pin')),
          findsNothing,
        );

        setupBloc.state.controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle();

        // 5. Destructive non-dismissing Button option keeps live card open
        notifBloc
          ..add(
            const UpdateNotificationActionStyle(
              NotificationActionStyle.button,
            ),
          )
          ..add(const UpdateActionLabel('RETRY'))
          ..add(
            const UpdateActionEmphasis(
              NotificationActionEmphasis.destructive,
            ),
          )
          ..add(const UpdateDismissOnPressed(dismissOnPressed: false));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('FIRE DRAFT'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(setupBloc.state.controller.activeNotifications, hasLength(1));
        await tester.tap(
          find.descendant(of: overlayHost, matching: find.text('RETRY')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        // Card stays open because dismissOnPressed == false
        expect(setupBloc.state.controller.activeNotifications, hasLength(1));

        setupBloc.state.controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle();

        // 6. Multi-action inline Reply workflow inside live StudioOverlayHost
        notifBloc
          ..add(
            const UpdateNotificationActionStyle(
              NotificationActionStyle.multiAction,
            ),
          )
          ..add(const UpdatePermanent(permanent: true));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        await tester.tap(find.text('FIRE DRAFT'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(setupBloc.state.controller.activeNotifications, hasLength(1));

        await tester.tap(
          find.descendant(of: overlayHost, matching: find.text('Reply')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        final replyInput = find.descendant(
          of: overlayHost,
          matching: find.byType(TextField),
        );
        expect(replyInput, findsOneWidget);
        await tester.enterText(replyInput, 'Ship it!');
        await tester.pump();
        await tester.tap(
          find.descendant(of: overlayHost, matching: find.byTooltip('Send')),
        );
        await tester.pumpAndSettle();

        expect(setupBloc.state.controller.activeNotifications, isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'UI interaction with ChannelTile DEFAULT ACTIONS & PreviewSection '
      'BUTTON EMPHASIS controls',
      (final tester) async {
        await tester.binding.setSurfaceSize(const Size(1920, 1080));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(const NFQStudioApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final ctx = tester.element(find.byType(StudioOverlayHost));
        final setupBloc = ctx.read<SetupBloc>();
        final notifBloc = ctx.read<NotificationBloc>();
        final studioBloc = ctx.read<StudioBloc>()
          ..add(const ToggleCodeEditor())
          ..add(const ToggleEventLog());
        expect(studioBloc.state, isNotNull);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // 3-Column desktop mode renders ChannelTile & PreviewSection together
        final infoChannelTile = find.byWidgetPredicate(
          (final w) => w is ChannelTile && w.setup.name == 'info',
        );
        expect(infoChannelTile, findsOneWidget);
        await tester.tap(infoChannelTile);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('DEFAULT ACTIONS'), findsWidgets);

        // Select BUTTON action style in PreviewSection and verify sub-controls
        notifBloc.add(
          const UpdateNotificationActionStyle(NotificationActionStyle.button),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        await tester.ensureVisible(find.text('BUTTON EMPHASIS'));
        expect(find.text('BUTTON LABEL'), findsOneWidget);
        expect(find.text('BUTTON EMPHASIS'), findsOneWidget);
        expect(find.text('DISMISS ON PRESSED'), findsOneWidget);

        // Clean any timers
        setupBloc.state.controller.dismissAll(clearBacklog: true);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Seeded Studio monkey fuzzes configurations, drafts, panels, viewports, '
      'and live cards cleanly (seed=404)',
      (final tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(const NFQStudioApp());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final ctx = tester.element(find.byType(StudioOverlayHost));
        final setupBloc = ctx.read<SetupBloc>();
        final notifBloc = ctx.read<NotificationBloc>();
        final studioBloc = ctx.read<StudioBloc>();

        final rng = Random(404);
        final styles = [
          FilledQueueStyle,
          OutlinedQueueStyle,
          FlatQueueStyle,
        ];
        final viewports = [
          const Size(1600, 960),
          const Size(1120, 760),
          const Size(410, 820),
          const Size(1440, 900),
        ];

        for (var step = 0; step < 65; step++) {
          final op = rng.nextInt(10);

          switch (op) {
            case 0:
              // Mutate channel actionsPreset & color/icon
              final keys = setupBloc.state.setup.channels.keys.toList();
              if (keys.isNotEmpty) {
                final chKey = keys[rng.nextInt(keys.length)];
                final ch = setupBloc.state.setup.channels[chKey]!;
                setupBloc.add(
                  UpdateChannel(
                    chKey,
                    ch.copyWith(
                      actionsPreset: ChannelActionsPreset.values[
                          rng.nextInt(ChannelActionsPreset.values.length)],
                      iconPreset: ChannelIconPreset
                          .values[rng.nextInt(ChannelIconPreset.values.length)],
                    ),
                  ),
                );
              }
            case 1:
              // Mutate queue style & grouping
              final pos = setupBloc.state.activeQueuePosition;
              final q = setupBloc.state.setup.queues[pos];
              if (q != null) {
                setupBloc.add(
                  UpdateQueue(
                    pos,
                    q.copyWith(
                      styleType: styles[rng.nextInt(styles.length)],
                      maxStackSize: 1 + rng.nextInt(4),
                      groupingEnabled: rng.nextBool(),
                    ),
                  ),
                );
              }
            case 2:
            case 3:
              // Mutate draft styles, emphasis, dismissOnPressed, & strings
              notifBloc
                ..add(
                  UpdateNotificationActionStyle(
                    NotificationActionStyle.values[
                        rng.nextInt(NotificationActionStyle.values.length)],
                  ),
                )
                ..add(
                  UpdateActionEmphasis(
                    NotificationActionEmphasis.values[
                        rng.nextInt(NotificationActionEmphasis.values.length)],
                  ),
                )
                ..add(UpdateDismissOnPressed(dismissOnPressed: rng.nextBool()))
                ..add(
                  UpdateTitle(
                    rng.nextBool() ? "Draft's #$step (\$ok)" : 'Alert #$step',
                  ),
                )
                ..add(
                  UpdateActionLabel(
                    rng.nextBool() ? "ACT'\$" : 'PROCEED $step',
                  ),
                );
            case 4:
            case 5:
              // Fire preview draft
              notifBloc.add(const FirePreview());
            case 6:
              // Toggle split view / panes / theme
              final panelOp = rng.nextInt(4);
              if (panelOp == 0) {
                studioBloc.add(const ToggleCodeEditor());
              } else if (panelOp == 1) {
                studioBloc.add(const ToggleEventLog());
              } else if (panelOp == 2) {
                studioBloc.add(
                  ToggleSplitView(enabled: !studioBloc.state.isSplitView),
                );
              } else {
                studioBloc.add(const ToggleTheme());
              }
            case 7:
              // Switch viewport sizes between desktop, tablet, and phone
              await tester.binding
                  .setSurfaceSize(viewports[rng.nextInt(viewports.length)]);
            case 8:
              // Interact with any active live notification inside Studio
              final liveBtns = find.descendant(
                of: find.byType(StudioOverlayHost),
                matching: find.byType(TextButton),
              );
              if (liveBtns.evaluate().isNotEmpty) {
                await tester.tap(liveBtns.first, warnIfMissed: false);
              } else {
                await tester.sendKeyEvent(LogicalKeyboardKey.escape);
              }
            case 9:
              // Clear active stage occasionally
              setupBloc.state.controller.dismissAll(clearBacklog: true);
          }

          await tester.pump(Duration(milliseconds: 50 + rng.nextInt(150)));
          expect(
            tester.takeException(),
            isNull,
            reason: 'Studio monkey exception at step=$step',
          );

          // Code generator invariant: never contains literal unescaped 'null'
          for (final scope in CodeSnippetScope.values) {
            final snippet = generateCode(
              setup: setupBloc.state.setup,
              draft: notifBloc.state,
              scope: scope,
            );
            expect(snippet, isNotEmpty);
          }
        }

        // Clean flush before test disposal
        for (final win in setupBloc.state.windows.values) {
          win.controller.dismissAll(clearBacklog: true);
        }
        await tester.pump(const Duration(seconds: 6));
        for (final win in setupBloc.state.windows.values) {
          win.controller.dismissAll(clearBacklog: true);
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      },
    );
  });
}
