import 'package:flutter/services.dart';
import 'package:flutter_notification_queue/flutter_notification_queue.dart';
import 'package:flutter_notification_queue/src/core/core.dart';
import 'package:flutter_notification_queue/src/notification/notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('QueueA11yAnnouncer', () {
    const announcer = QueueA11yAnnouncer();

    testWidgets('no-ops when enableLiveRegions is false', (final tester) async {
      const options = NotificationA11yOptions(enableLiveRegions: false);
      final notification = NotificationWidget(
        message: 'Test message',
        priority: NotificationPriority.critical,
      );

      // Should complete cleanly without throwing
      announcer.announce(notification, options: options);
    });

    testWidgets('no-ops when priority is below announcePriorityThreshold',
        (final tester) async {
      const options = NotificationA11yOptions(
        enableLiveRegions: true,
        announcePriorityThreshold: NotificationPriority.high,
      );
      final notification = NotificationWidget(
        message: 'Low priority message',
        priority: NotificationPriority.low,
      );

      // Should complete cleanly without announcing
      announcer.announce(notification, options: options);
    });

    testWidgets('announces high priority notification with title and message',
        (final tester) async {
      const options = NotificationA11yOptions(
        enableLiveRegions: true,
        announcePriorityThreshold: NotificationPriority.high,
      );
      final notification = NotificationWidget(
        title: 'Alert',
        message: 'Server unreachable',
        priority: NotificationPriority.critical,
      );

      announcer.announce(notification, options: options);
    });

    testWidgets('announces notification with message only',
        (final tester) async {
      const options = NotificationA11yOptions(
        enableLiveRegions: true,
        announcePriorityThreshold: NotificationPriority.normal,
      );
      final notification = NotificationWidget(
        message: 'Simple message',
        priority: NotificationPriority.normal,
      );

      announcer.announce(notification, options: options);
    });

    testWidgets(
      'estimates RTL text direction for RTL announcements',
      (final tester) async {
        final logs = <Map<String, dynamic>>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<dynamic>(
          SystemChannels.accessibility,
          (final dynamic message) async {
            if (message is Map<dynamic, dynamic>) {
              logs.add(Map<String, dynamic>.from(message));
            }
            return null;
          },
        );
        addTearDown(
          () => TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .setMockDecodedMessageHandler<dynamic>(
            SystemChannels.accessibility,
            null,
          ),
        );

        const options = NotificationA11yOptions(
          enableLiveRegions: true,
          announcePriorityThreshold: NotificationPriority.normal,
        );
        final notification = NotificationWidget(
          title: 'تنبيه',
          message: 'تم الإرسال بنجاح',
          priority: NotificationPriority.normal,
        );

        announcer.announce(notification, options: options);
        await tester.pump();

        expect(logs, isNotEmpty);
        final data = Map<String, dynamic>.from(logs.last['data'] as Map);
        expect(data['message'], equals('تنبيه: تم الإرسال بنجاح'));
        expect(data['textDirection'], equals(TextDirection.rtl.index));
      },
    );
  });
}
