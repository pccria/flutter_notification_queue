import 'package:flutter/material.dart';

import '../core/core.dart';
import '../notification/notification.dart';

/// Builder function for custom queue overflow indicators.
typedef QueueIndicatorBuilder = Widget? Function(
  int pendingNotificationsCount,
);

/// Builder function for custom notification context menus.
typedef NotificationContextMenuBuilder = List<PopupMenuEntry<void>> Function(
  BuildContext context,
  AppNotification notification,
  NotificationController? controller,
);
