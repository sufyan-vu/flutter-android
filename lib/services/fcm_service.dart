
import 'dart:async';
import 'dart:convert';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'api_service.dart';
import 'notification_navigation_service.dart';

class FcmService {
  FcmService._();

  static final FcmService instance = FcmService._();

  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _installationKey = 'hospital_installation_id';

  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedAppSubscription;

  String? _accessToken;

  bool _localNotificationsInitialized = false;
  bool _tapHandlersInitialized = false;

  Future<String> getInstallationId() async {
    String? installationId = await _storage.read(key: _installationKey);

    if (installationId == null || installationId.isEmpty) {
      installationId = const Uuid().v4();

      await _storage.write(
        key: _installationKey,
        value: installationId,
      );
    }

    return installationId;
  }

  Future<String> _getDeviceName() async {
    if (kIsWeb) return 'Web Browser';

    if (defaultTargetPlatform == TargetPlatform.android) {
      final info = await _deviceInfo.androidInfo;

      final manufacturer = info.manufacturer.trim();
      final model = info.model.trim();

      if (manufacturer.isEmpty) {
        return model.isEmpty ? 'Android Device' : model;
      }

      if (model.isEmpty) return manufacturer;

      if (model.toLowerCase().startsWith(manufacturer.toLowerCase())) {
        return model;
      }

      return '$manufacturer $model';
    }

    return 'Unknown Device';
  }

  Future<void> _initializeLocalNotifications() async {
    if (_localNotificationsInitialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        _handleLocalNotificationTap(response.payload);
      },
    );

    const channel = AndroidNotificationChannel(
      'hospital_notifications',
      'Hospital Notifications',
      description: 'Notifications from Hospital Operations.',
      importance: Importance.high,
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.createNotificationChannel(channel);

    _localNotificationsInitialized = true;
  }

  void _handleLocalNotificationTap(String? payload) {
    if (payload == null || payload.isEmpty) return;

    try {
      final decoded = jsonDecode(payload);

      if (decoded is Map) {
        NotificationNavigationService.handleNotificationTap(
          Map<String, dynamic>.from(decoded),
        );
      }
    } catch (e) {
      debugPrint('Invalid local notification payload: $e');
    }
  }

  void _handleFirebaseNotificationTap(RemoteMessage message) {
    NotificationNavigationService.handleNotificationTap(
      Map<String, dynamic>.from(message.data),
    );
  }

  Future<void> _setupNotificationTapHandlers() async {
    if (_tapHandlersInitialized) return;

    _tapHandlersInitialized = true;

    await _initializeLocalNotifications();

    _openedAppSubscription ??=
        FirebaseMessaging.onMessageOpenedApp.listen(
      _handleFirebaseNotificationTap,
    );

    // Handles an FCM notification that launched the terminated app.
    final initialMessage = await _messaging.getInitialMessage();

    if (initialMessage != null) {
      _handleFirebaseNotificationTap(initialMessage);
    }

    // Handles a local notification that launched the terminated app.
    final launchDetails =
        await _localNotifications.getNotificationAppLaunchDetails();

    if (launchDetails?.didNotificationLaunchApp == true) {
      _handleLocalNotificationTap(
        launchDetails?.notificationResponse?.payload,
      );
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final title =
        message.notification?.title ??
        message.data['title']?.toString() ??
        'Hospital Operations';

    final body =
        message.notification?.body ??
        message.data['body']?.toString() ??
        'You have a new notification.';

    final notificationId =
        message.messageId?.hashCode ??
        DateTime.now().microsecondsSinceEpoch.remainder(2147483647);

    const notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        'hospital_notifications',
        'Hospital Notifications',
        channelDescription: 'Notifications from Hospital Operations.',
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
      ),
    );

    await _localNotifications.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: jsonEncode(message.data),
    );
  }

  Future<void> initialize(String accessToken) async {
    _accessToken = accessToken;

    try {
      final installationId = await getInstallationId();
      final deviceName = await _getDeviceName();

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint('Notification permission denied.');
        return;
      }

      await _setupNotificationTapHandlers();

      await _foregroundSubscription?.cancel();

      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        (RemoteMessage message) async {
          try {
            await _showForegroundNotification(message);
          } catch (e) {
            debugPrint('Foreground notification failed: $e');
          }
        },
      );

      await _tokenSubscription?.cancel();

      _tokenSubscription = _messaging.onTokenRefresh.listen(
        (newToken) async {
          try {
            await _registerToken(
              token: newToken,
              installationId: installationId,
              deviceName: deviceName,
            );
          } catch (e) {
            debugPrint('FCM token refresh failed: $e');
          }
        },
      );

      final token = await _messaging.getToken();

      if (token != null) {
        await _registerToken(
          token: token,
          installationId: installationId,
          deviceName: deviceName,
        );
      }
    } catch (e) {
      debugPrint('FCM initialization failed: $e');
    }
  }

  Future<void> _registerToken({
    required String token,
    required String installationId,
    required String deviceName,
  }) async {
    final accessToken = _accessToken;

    if (accessToken == null) return;

    await ApiService.post(
      '/device-tokens',
      token: accessToken,
      body: {
        'installation_id': installationId,
        'token': token,
        'platform': 'android',
        'device_name': deviceName,
      },
    );

    debugPrint('FCM device registered: $deviceName');
  }

  Future<void> unregisterDevice() async {
    final accessToken = _accessToken;

    try {
      if (accessToken != null) {
        final installationId = await getInstallationId();

        await ApiService.delete(
          '/device-tokens',
          token: accessToken,
          body: {
            'installation_id': installationId,
          },
        );
      }
    } catch (e) {
      debugPrint('Could not revoke FCM device: $e');
    }

    await _tokenSubscription?.cancel();
    await _foregroundSubscription?.cancel();

    _tokenSubscription = null;
    _foregroundSubscription = null;
    _accessToken = null;
  }
}
