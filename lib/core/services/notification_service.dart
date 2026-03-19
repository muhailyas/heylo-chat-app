import 'dart:convert';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/session/session_store.dart';
import '../../main.dart';
import '../router/route_generator.dart';

// Top-level handler for background messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // If you need to access Supabase/Firebase here, initialize them.
  // For basic display, Firebase SDK handles "notification" payload automatically.
  // "data" payload needs manual handling if you want to show notification manually.
  debugPrint("Handling a background message: ${message.messageId}");
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  String? _myId;

  Future<void> init(Ref ref, {required String? myId}) async {
    _myId = myId;
    if (_isInitialized) return;

    // 1. Request Permission
    await _requestPermission();

    // 2. Init Local Notifications (for Foreground display)
    await _initLocalNotifications();

    // 3. Setup detailed listeners
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Foreground Message Handler
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      _showForegroundNotification(message);
    });

    // App Opened from Background
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleMessageInteraction(message);
    });

    // Check if app was opened from Terminated state
    final initialMessage = await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageInteraction(initialMessage);
    }

    // 4. Get & Save Token
    final token = await _firebaseMessaging.getToken();
    if (token != null) {
      await _saveToken(ref, token);
    }

    // Listen for refresh
    _firebaseMessaging.onTokenRefresh.listen((newToken) {
      _saveToken(ref, newToken);
    });

    // 5. Listen to Database Realtime -> DISABLED to prevent Duplicate Notifications (FCM handles it)
    // if (myId != null) {
    //   _listenToIncomingMessages(ref, myId);
    // }

    _isInitialized = true;
    debugPrint('[NotificationService] Initialized');
  }

  Future<void> _requestPermission() async {
    final settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    debugPrint(
      '[NotificationService] Permission status: ${settings.authorizationStatus}',
    );
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings =
        DarwinInitializationSettings(); // Handles legacy iOS logic if needed

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        // Handle foreground notification tap
        if (response.payload != null) {
          try {
            final data = jsonDecode(response.payload!);
            _navigate(data);
          } catch (e) {
            debugPrint('[NotificationService] Error parsing payload: $e');
          }
        }
      },
    );

    // Create Channel for Android (High Importance)
    if (Platform.isAndroid) {
      const channel = AndroidNotificationChannel(
        'high_importance_channel', // id
        'High Importance Notifications', // title
        description: 'This channel is used for important notifications.',
        importance: Importance.max,
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(channel);
    }
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification != null) {
      await _showLocalNotification(
        id: notification.hashCode,
        title: notification.title ?? 'New Message',
        body: notification.body ?? '',
        payload: message.data,
      );
    }
  }

  Future<void> testNotification() async {
    const androidDetails = AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      icon: '@mipmap/ic_launcher',
      importance: Importance.max,
      priority: Priority.high,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    await _localNotifications.show(
      0,
      'Test Notification',
      'This is a test notification to verify the fix.',
      details,
      payload: jsonEncode({'type': 'test'}),
    );
  }

  void _handleMessageInteraction(RemoteMessage message) {
    _navigate(message.data);
  }

  Future<void> _saveToken(Ref ref, String token) async {
    debugPrint('[NotificationService] Saving FCM Token for user $_myId...');

    if (_myId == null) {
      debugPrint(
        '[NotificationService] ERROR: myId is null. Cannot save token yet.',
      );
      return;
    }

    try {
      final deviceId = await SessionStore.getDeviceId();
      String deviceName = 'Unknown Device';

      try {
        final deviceInfo = DeviceInfoPlugin();
        if (Platform.isAndroid) {
          final androidInfo = await deviceInfo.androidInfo;
          deviceName = '${androidInfo.brand} ${androidInfo.model}';
        } else if (Platform.isIOS) {
          final iosInfo = await deviceInfo.iosInfo;
          deviceName = iosInfo.name;
        }
      } catch (_) {}

      debugPrint(
        '[NotificationService] Upserting user_devices: user=$_myId, device=$deviceId name=$deviceName',
      );

      await Supabase.instance.client.from('user_devices').upsert({
        'user_id': _myId,
        'device_id': deviceId,
        'device_name': deviceName,
        'fcm_token': token,
        'platform': Platform.isAndroid ? 'android' : 'ios',
        'last_active': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id, device_id');

      debugPrint('[NotificationService] FCM Token updated.');
    } catch (e) {
      debugPrint('[NotificationService] Failed to save token: $e');
    }
  }

  void _navigate(Map<String, dynamic> data) {
    final type = data['type'];
    if (type == 'chat') {
      final peerId = data['peer_id'];
      final isGroup = data['is_group'] == 'true';
      if (peerId != null) {
        navigatorKey.currentState?.pushNamed(
          RouteGenerator.chatRoom,
          arguments: ChatRoomArgs(
            name: data['name'] ?? 'Chat',
            peerId: peerId,
            isGroup: isGroup,
            avatarUrl: data['sender_avatar'] ?? '', // Pass Avatar URL
            phone: '',
            heroTag: 'nav_$peerId',
          ),
        );
      }
    }
  }

  // ... (Rest of code) ...

  // Commented out to prevent duplicates
  /*
  void _listenToIncomingMessages(Ref ref, String myId) {
    // ...
  }
  */

  Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    required Map<String, dynamic> payload,
  }) async {
    final avatarUrl = payload['sender_avatar'] as String?;
    AndroidBitmap<Object>? largeIcon;
    dynamic
    personIcon; // Use dynamic to handle potential unexported type issues

    if (avatarUrl != null && avatarUrl.isNotEmpty) {
      try {
        final bytes = await _downloadImage(avatarUrl);
        if (bytes != null) {
          largeIcon = ByteArrayAndroidBitmap(bytes);
          personIcon = ByteArrayAndroidIcon(bytes);
        }
      } catch (e) {
        debugPrint('[NotificationService] Failed to download avatar: $e');
      }
    }

    // Messaging Style (Premium Chat Look)
    // Note: title is typically the Sender's Name here
    final person = Person(name: title, icon: personIcon, important: true);

    final messagingStyle = MessagingStyleInformation(
      person,
      messages: [Message(body, DateTime.now(), person)],
      groupConversation: payload['is_group'] == 'true',
      conversationTitle: payload['is_group'] == 'true' ? title : null,
    );

    // Android Specifics
    final androidDetails = AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      icon: '@mipmap/ic_launcher', // Small App Icon (Header)
      importance: Importance.max,
      priority: Priority.max,
      largeIcon: largeIcon, // Profile Image (Side)
      styleInformation: messagingStyle,
      showWhen: true,
      category: AndroidNotificationCategory.message,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        interruptionLevel: InterruptionLevel.active,
      ),
    );

    await _localNotifications.show(
      id,
      title,
      body,
      details,
      payload: jsonEncode(payload),
    );
  }

  Future<Uint8List?> _downloadImage(String url) async {
    debugPrint('[NotificationService] Downloading avatar from: $url');
    try {
      final response = await http.get(Uri.parse(url));
      if (response.statusCode == 200) {
        debugPrint(
          '[NotificationService] Avatar downloaded: ${response.bodyBytes.length} bytes',
        );
        return response.bodyBytes;
      } else {
        debugPrint(
          '[NotificationService] Avatar download failed: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('[NotificationService] Avatar download exception: $e');
    }
    return null;
  }
}
