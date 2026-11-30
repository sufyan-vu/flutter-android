
import 'package:flutter/material.dart';

import '../screens/maintenance/maintenance_request_details_screen.dart';

class NotificationNavigationService {
  NotificationNavigationService._();

  static bool _isAuthenticated = false;
  static bool _isOpening = false;

  static Map<String, dynamic>? _pendingNotification;

  static void setAuthenticated(bool authenticated) {
    _isAuthenticated = authenticated;

    if (authenticated) {
      _openPendingNotification();
    }
  }

  static void handleNotificationTap(Map<String, dynamic> data) {
    final type = data['type']?.toString();

    final requestId = int.tryParse(
      data['maintenance_request_id']?.toString() ?? '',
    );

    if (type != 'maintenance' || requestId == null || requestId <= 0) {
      debugPrint('Unsupported notification destination: $data');
      return;
    }

    _pendingNotification = {
      'type': type,
      'maintenance_request_id': requestId,
    };

    _openPendingNotification();
  }

  static void _openPendingNotification() {
    if (!_isAuthenticated || _isOpening || _pendingNotification == null) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isAuthenticated || _isOpening || _pendingNotification == null) {
        return;
      }

      final navigator = navigatorKey.currentState;

      if (navigator == null) return;

      final notification = _pendingNotification!;
      final requestId =
          notification['maintenance_request_id'] as int;

      _pendingNotification = null;
      _isOpening = true;

      navigator
          .push(
            MaterialPageRoute(
              builder: (_) =>
                  MaintenanceRequestDetailsScreen(requestId: requestId),
            ),
          )
          .whenComplete(() {
            _isOpening = false;
          });
    });
  }

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
}
