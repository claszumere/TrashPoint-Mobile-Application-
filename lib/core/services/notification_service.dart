// lib/core/services/notification_service.dart

import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;

/// Background message handler - must be top-level function
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  log('📩 Background message received: ${message.messageId}');
  await NotificationService._handleBackgroundMessage(message);
}

/// Notification payload model for navigation
class NotificationPayload {
  final String? type;
  final String? id;
  final String? route;
  final Map<String, dynamic>? data;

  NotificationPayload({
    this.type,
    this.id,
    this.route,
    this.data,
  });

  factory NotificationPayload.fromJson(Map<String, dynamic> json) {
    return NotificationPayload(
      type: json['type'] as String?,
      id: json['id'] as String?,
      route: json['route'] as String?,
      data: json['data'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type,
        'id': id,
        'route': route,
        'data': data,
      };

  String toJsonString() => jsonEncode(toJson());

  static NotificationPayload? fromJsonString(String? jsonString) {
    if (jsonString == null || jsonString.isEmpty) return null;
    try {
      return NotificationPayload.fromJson(jsonDecode(jsonString));
    } catch (e) {
      log('Error parsing notification payload: $e');
      return null;
    }
  }
}

/// Notification channel types
enum NotificationChannel {
  general('trashpoint_general', 'General', 'General notifications'),
  collection('trashpoint_collection', 'Collection', 'Collection reminders and updates'),
  violation('trashpoint_violation', 'Violations', 'Violation alerts'),
  announcement('trashpoint_announcement', 'Announcements', 'System announcements'),
  sync('trashpoint_sync', 'Sync Status', 'Offline sync notifications'),
  schedule('trashpoint_schedule', 'Schedule', 'Schedule reminders');

  final String id;
  final String name;
  final String description;

  const NotificationChannel(this.id, this.name, this.description);
}

/// Handles both push and local notifications for TrashPoint
class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  // Stream controller for notification taps
  static final StreamController<NotificationPayload> _notificationTapController =
      StreamController<NotificationPayload>.broadcast();

  /// Stream to listen for notification taps (for navigation)
  static Stream<NotificationPayload> get onNotificationTap =>
      _notificationTapController.stream;

  // Callback for notification taps (alternative to stream)
  static Function(NotificationPayload)? onNotificationTapCallback;

  // Track if initialized
  static bool _isInitialized = false;

  // ================= INITIALIZATION =================

  /// Initialize notification service
  static Future<void> initialize({
    Function(NotificationPayload)? onTapCallback,
  }) async {
    if (_isInitialized) {
      log('⚠️ NotificationService already initialized');
      return;
    }

    try {
      log('🔔 Initializing NotificationService...');

      // Set callback
      onNotificationTapCallback = onTapCallback;

      // Initialize timezone for scheduled notifications
      tz_data.initializeTimeZones();

      // Request permission
      await _requestPermission();

      // Initialize local notifications
      await _initializeLocalNotifications();

      // Create notification channels (Android 8.0+)
      await _createNotificationChannels();

      // Setup Firebase messaging handlers
      await _setupFirebaseMessaging();

      // Handle notification that opened the app
      await _handleInitialMessage();

      _isInitialized = true;
      log('✅ NotificationService initialized successfully');
    } catch (e) {
      log('❌ Error initializing NotificationService: $e');
      rethrow;
    }
  }

  /// Request notification permission
  static Future<bool> _requestPermission() async {
    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
        announcement: true,
        carPlay: false,
        criticalAlert: false,
      );

      final isGranted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;

      log('🔔 Notification permission: ${settings.authorizationStatus}');
      return isGranted;
    } catch (e) {
      log('❌ Error requesting permission: $e');
      return false;
    }
  }

  /// Initialize local notifications plugin - FIXED
  static Future<void> _initializeLocalNotifications() async {
    // Android settings
    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    // iOS settings - FIXED: removed deprecated onDidReceiveLocalNotification
    const DarwinInitializationSettings iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _local.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationResponse,
      onDidReceiveBackgroundNotificationResponse: _onBackgroundNotificationResponse,
    );

    log('✅ Local notifications initialized');
  }

  /// Create notification channels for Android
  static Future<void> _createNotificationChannels() async {
    if (!Platform.isAndroid) return;

    final androidPlugin = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (androidPlugin == null) return;

    // Create channels for each type
    for (final channel in NotificationChannel.values) {
      await androidPlugin.createNotificationChannel(
        AndroidNotificationChannel(
          channel.id,
          channel.name,
          description: channel.description,
          importance: _getImportanceForChannel(channel),
          playSound: true,
          enableVibration: true,
          showBadge: true,
        ),
      );
    }

    log('✅ Notification channels created');
  }

  /// Get importance level for each channel type
  static Importance _getImportanceForChannel(NotificationChannel channel) {
    switch (channel) {
      case NotificationChannel.violation:
        return Importance.high;
      case NotificationChannel.collection:
      case NotificationChannel.schedule:
        return Importance.high;
      case NotificationChannel.announcement:
        return Importance.defaultImportance;
      case NotificationChannel.sync:
        return Importance.low;
      case NotificationChannel.general:
        return Importance.defaultImportance;
    }
  }

  /// Setup Firebase messaging handlers
  static Future<void> _setupFirebaseMessaging() async {
    // Set background message handler
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    // Foreground message handling
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

    // Handle notification tap when app is in background
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);

    log('✅ Firebase messaging handlers setup');
  }

  /// Handle the initial message if app was opened from notification
  static Future<void> _handleInitialMessage() async {
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      log('📩 App opened from notification: ${initialMessage.messageId}');
      _handleNotificationTap(initialMessage.data);
    }
  }

  // ================= MESSAGE HANDLERS =================

  /// Handle foreground messages
  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    log('📩 Foreground message: ${message.notification?.title}');

    if (message.notification != null) {
      await showNotification(
        title: message.notification?.title ?? 'TrashPoint',
        body: message.notification?.body ?? '',
        channel: _getChannelFromData(message.data),
        payload: NotificationPayload(
          type: message.data['type'],
          id: message.data['id'],
          route: message.data['route'],
          data: message.data,
        ),
      );
    }
  }

  /// Handle background messages
  static Future<void> _handleBackgroundMessage(RemoteMessage message) async {
    log('📩 Background message: ${message.notification?.title}');
  }

  /// Handle notification tap when app was in background
  static void _handleMessageOpenedApp(RemoteMessage message) {
    log('📩 Notification opened app: ${message.notification?.title}');
    _handleNotificationTap(message.data);
  }

  /// Handle notification response (tap)
  static void _onNotificationResponse(NotificationResponse response) {
    log('🔔 Notification tapped: ${response.payload}');
    final payload = NotificationPayload.fromJsonString(response.payload);
    if (payload != null) {
      _handleNotificationTap(payload.toJson());
    }
  }

  /// Background notification response handler
  @pragma('vm:entry-point')
  static void _onBackgroundNotificationResponse(NotificationResponse response) {
    log('🔔 Background notification tapped: ${response.payload}');
  }

  /// Process notification tap for navigation
  static void _handleNotificationTap(Map<String, dynamic> data) {
    final payload = NotificationPayload(
      type: data['type']?.toString(),
      id: data['id']?.toString(),
      route: data['route']?.toString(),
      data: data,
    );

    // Emit to stream
    _notificationTapController.add(payload);

    // Call callback if set
    onNotificationTapCallback?.call(payload);

    log('🔔 Notification tap handled: ${payload.type}');
  }

  /// Get channel from message data
  static NotificationChannel _getChannelFromData(Map<String, dynamic> data) {
    final type = data['type']?.toString().toLowerCase();
    switch (type) {
      case 'collection':
        return NotificationChannel.collection;
      case 'violation':
        return NotificationChannel.violation;
      case 'announcement':
        return NotificationChannel.announcement;
      case 'schedule':
        return NotificationChannel.schedule;
      case 'sync':
        return NotificationChannel.sync;
      default:
        return NotificationChannel.general;
    }
  }

  // ================= SHOW NOTIFICATIONS =================

  /// Show a local notification
  static Future<void> showNotification({
    required String title,
    required String body,
    NotificationChannel channel = NotificationChannel.general,
    NotificationPayload? payload,
    int? id,
  }) async {
    try {
      final notificationId = id ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;

      final AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: _getImportanceForChannel(channel),
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
        groupKey: 'com.trashpoint.${channel.id}',
        setAsGroupSummary: false,
        styleInformation: BigTextStyleInformation(body),
        color: _getColorForChannel(channel),
      );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _local.show(
        notificationId,
        title,
        body,
        platformDetails,
        payload: payload?.toJsonString(),
      );

      log('✅ Notification shown: $title');
    } catch (e) {
      log('❌ Error showing notification: $e');
    }
  }

  /// Get color for notification based on channel
  static Color _getColorForChannel(NotificationChannel channel) {
    switch (channel) {
      case NotificationChannel.collection:
        return const Color(0xFF4CAF50); // Green
      case NotificationChannel.violation:
        return const Color(0xFFF44336); // Red
      case NotificationChannel.announcement:
        return const Color(0xFF2196F3); // Blue
      case NotificationChannel.schedule:
        return const Color(0xFFFF9800); // Orange
      case NotificationChannel.sync:
        return const Color(0xFF9E9E9E); // Grey
      case NotificationChannel.general:
        return const Color(0xFF4CAF50); // Green (TrashPoint primary)
    }
  }

  // ================= SPECIFIC NOTIFICATION TYPES =================

  /// Show collection reminder notification
  static Future<void> showCollectionReminder({
    required String title,
    required String body,
    String? scheduleId,
  }) async {
    await showNotification(
      title: title,
      body: body,
      channel: NotificationChannel.collection,
      payload: NotificationPayload(
        type: 'collection',
        id: scheduleId,
        route: '/collector/calendar',
      ),
    );
  }

  /// Show violation notification
  static Future<void> showViolationNotification({
    required String title,
    required String body,
    String? violationId,
  }) async {
    await showNotification(
      title: title,
      body: body,
      channel: NotificationChannel.violation,
      payload: NotificationPayload(
        type: 'violation',
        id: violationId,
        route: '/resident/violations',
      ),
    );
  }

  /// Show announcement notification
  static Future<void> showAnnouncementNotification({
    required String title,
    required String body,
    String? announcementId,
  }) async {
    await showNotification(
      title: title,
      body: body,
      channel: NotificationChannel.announcement,
      payload: NotificationPayload(
        type: 'announcement',
        id: announcementId,
        route: '/announcements',
      ),
    );
  }

  /// Show schedule notification
  static Future<void> showScheduleNotification({
    required String title,
    required String body,
    String? scheduleId,
  }) async {
    await showNotification(
      title: title,
      body: body,
      channel: NotificationChannel.schedule,
      payload: NotificationPayload(
        type: 'schedule',
        id: scheduleId,
        route: '/schedules',
      ),
    );
  }

  // ================= SYNC NOTIFICATIONS =================

  /// Show sync status notification
  static Future<void> showSyncNotification({
    required String title,
    required String body,
    bool isSuccess = true,
  }) async {
    await showNotification(
      title: title,
      body: body,
      channel: NotificationChannel.sync,
      payload: NotificationPayload(
        type: 'sync',
        data: {'success': isSuccess},
      ),
    );
  }

  /// Show offline save notification
  static Future<void> showOfflineSaveNotification({
    required int pendingCount,
  }) async {
    await showNotification(
      title: 'Saved Offline',
      body: 'You have $pendingCount item${pendingCount > 1 ? 's' : ''} waiting to sync.',
      channel: NotificationChannel.sync,
      id: 9999,
    );
  }

  /// Show sync complete notification
  static Future<void> showSyncCompleteNotification({
    required int syncedCount,
    int failedCount = 0,
  }) async {
    final hasFailures = failedCount > 0;
    await showNotification(
      title: hasFailures ? 'Sync Partially Complete' : 'Sync Complete',
      body: hasFailures
          ? 'Synced $syncedCount items. $failedCount failed to sync.'
          : 'Successfully synced $syncedCount item${syncedCount > 1 ? 's' : ''}.',
      channel: NotificationChannel.sync,
      id: 9998,
    );
  }

  /// Show back online notification
  static Future<void> showBackOnlineNotification({
    int pendingCount = 0,
  }) async {
    await showNotification(
      title: 'Back Online',
      body: pendingCount > 0
          ? 'Connection restored. Syncing $pendingCount pending item${pendingCount > 1 ? 's' : ''}...'
          : 'Connection restored.',
      channel: NotificationChannel.sync,
      id: 9997,
    );
  }

  // ================= SCHEDULED NOTIFICATIONS - FIXED =================

  /// Schedule a notification for a specific time
  static Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    NotificationChannel channel = NotificationChannel.schedule,
    NotificationPayload? payload,
  }) async {
    try {
      final AndroidNotificationDetails androidDetails =
          AndroidNotificationDetails(
        channel.id,
        channel.name,
        channelDescription: channel.description,
        importance: Importance.high,
        priority: Priority.high,
      );

      const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      final NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      // FIXED: Removed deprecated uiLocalNotificationDateInterpretation parameter
      await _local.zonedSchedule(
        id,
        title,
        body,
        tz.TZDateTime.from(scheduledDate, tz.local),
        platformDetails,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload?.toJsonString(),
      );

      log('✅ Notification scheduled for: $scheduledDate');
    } catch (e) {
      log('❌ Error scheduling notification: $e');
    }
  }

  /// Schedule a collection reminder
  static Future<void> scheduleCollectionReminder({
    required String scheduleId,
    required DateTime collectionTime,
    required String area,
    Duration beforeDuration = const Duration(hours: 1),
  }) async {
    final reminderTime = collectionTime.subtract(beforeDuration);

    if (reminderTime.isBefore(DateTime.now())) {
      log('⚠️ Reminder time is in the past, skipping');
      return;
    }

    await scheduleNotification(
      id: scheduleId.hashCode,
      title: 'Collection Reminder',
      body: 'Garbage collection in $area starts in ${beforeDuration.inMinutes} minutes.',
      scheduledDate: reminderTime,
      channel: NotificationChannel.schedule,
      payload: NotificationPayload(
        type: 'schedule',
        id: scheduleId,
        route: '/schedules',
      ),
    );
  }

  /// Cancel a scheduled notification
  static Future<void> cancelScheduledNotification(int id) async {
    try {
      await _local.cancel(id);
      log('✅ Cancelled notification: $id');
    } catch (e) {
      log('❌ Error cancelling notification: $e');
    }
  }

  /// Cancel all scheduled notifications
  static Future<void> cancelAllScheduledNotifications() async {
    try {
      await _local.cancelAll();
      log('✅ Cancelled all notifications');
    } catch (e) {
      log('❌ Error cancelling all notifications: $e');
    }
  }

  // ================= TOKEN MANAGEMENT =================

  /// Get FCM device token
  static Future<String?> getDeviceToken() async {
    try {
      final token = await _messaging.getToken();
      log('🔑 FCM Token: ${token?.substring(0, 20)}...');
      return token;
    } catch (e) {
      log('❌ FCM token error: $e');
      return null;
    }
  }

  /// Listen for token refresh
  static void onTokenRefresh(Function(String) callback) {
    _messaging.onTokenRefresh.listen((token) {
      log('🔄 FCM Token refreshed');
      callback(token);
    });
  }

  // ================= TOPIC SUBSCRIPTION =================

  /// Subscribe to a topic
  static Future<void> subscribeToTopic(String topic) async {
    try {
      await _messaging.subscribeToTopic(topic);
      log('✅ Subscribed to topic: $topic');
    } catch (e) {
      log('❌ Error subscribing to topic: $e');
    }
  }

  /// Unsubscribe from a topic
  static Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _messaging.unsubscribeFromTopic(topic);
      log('✅ Unsubscribed from topic: $topic');
    } catch (e) {
      log('❌ Error unsubscribing from topic: $e');
    }
  }

  /// Subscribe to role-based topics
  static Future<void> subscribeToRoleTopics(String userType) async {
    await subscribeToTopic('all_users');
    
    if (userType == 'resident') {
      await subscribeToTopic('residents');
    } else if (userType == 'collector') {
      await subscribeToTopic('collectors');
    }
  }

  /// Unsubscribe from all role topics
  static Future<void> unsubscribeFromAllTopics() async {
    await unsubscribeFromTopic('all_users');
    await unsubscribeFromTopic('residents');
    await unsubscribeFromTopic('collectors');
  }

  // ================= UTILITY METHODS =================

  /// Check if notifications are enabled
  static Future<bool> areNotificationsEnabled() async {
    if (Platform.isAndroid) {
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await androidPlugin?.areNotificationsEnabled() ?? false;
    }
    return true;
  }

  /// Get pending notifications
  static Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return await _local.pendingNotificationRequests();
  }

  /// Get active notifications (Android only)
  static Future<List<ActiveNotification>> getActiveNotifications() async {
    if (Platform.isAndroid) {
      final androidPlugin = _local.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await androidPlugin?.getActiveNotifications() ?? [];
    }
    return [];
  }

  /// Dispose service
  static void dispose() {
    _notificationTapController.close();
  }
}