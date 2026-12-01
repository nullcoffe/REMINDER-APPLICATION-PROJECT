import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class LocalNotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;
  static Future<void>? _initializationFuture;

  WebFlutterLocalNotificationsPlugin? get _webPlugin {
    return _notifications
        .resolvePlatformSpecificImplementation<
          WebFlutterLocalNotificationsPlugin
        >();
  }

  // =====================================================
  // INITIALIZE
  // =====================================================

  Future<void> initialize() async {
    if (_initialized) return;

    final pending = _initializationFuture;

    if (pending != null) {
      await pending;
      return;
    }

    final future = _initializeInternal();
    _initializationFuture = future;

    try {
      await future;
      _initialized = true;

      debugPrint('LocalNotificationService initialized.');
    } finally {
      if (identical(_initializationFuture, future)) {
        _initializationFuture = null;
      }
    }
  }

  Future<void> _initializeInternal() async {
    if (kIsWeb) {
      if (!WebFlutterLocalNotificationsPlugin.isSupported) {
        throw UnsupportedError(
          'Browser tidak mendukung Web Notifications API.',
        );
      }

      final webPlugin = _webPlugin;

      if (webPlugin == null) {
        throw StateError('Web notification plugin tidak tersedia.');
      }

      final initialized = await webPlugin.initialize();

      if (initialized != true) {
        throw StateError('Gagal menginisialisasi notifikasi browser.');
      }

      return;
    }

    tz_data.initializeTimeZones();

    final timezoneInfo = await FlutterTimezone.getLocalTimezone();

    tz.setLocalLocation(tz.getLocation(timezoneInfo.identifier));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _notifications.initialize(
      settings: const InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      ),
    );
  }

  // =====================================================
  // CHECK PERMISSION
  // =====================================================

  Future<bool> isPermissionGranted() async {
    try {
      await initialize();

      if (kIsWeb) {
        return _webPlugin?.permissionStatus ==
            WebNotificationPermission.granted;
      }

      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (androidPlugin != null) {
        return await androidPlugin.areNotificationsEnabled() ?? false;
      }

      final iosPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

      if (iosPlugin != null) {
        final permissions = await iosPlugin.checkPermissions();

        return permissions?.isEnabled ?? false;
      }

      return false;
    } catch (error) {
      debugPrint('Permission check error: $error');
      return false;
    }
  }

  // =====================================================
  // REQUEST PERMISSION
  // =====================================================

  Future<bool> requestPermission() async {
    try {
      await initialize();

      if (kIsWeb) {
        final webPlugin = _webPlugin;

        if (webPlugin == null) return false;

        if (webPlugin.permissionStatus == WebNotificationPermission.granted) {
          return true;
        }

        final result = await webPlugin.requestNotificationsPermission();

        return result == true ||
            webPlugin.permissionStatus == WebNotificationPermission.granted;
      }

      final iosPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();

      if (iosPlugin != null) {
        return await iosPlugin.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }

      final androidPlugin = _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();

      if (androidPlugin != null) {
        return await androidPlugin.requestNotificationsPermission() ?? false;
      }

      return false;
    } catch (error, stackTrace) {
      debugPrint('Request permission error: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  // =====================================================
  // NOTIFICATION ID
  // =====================================================

  int _createNotificationId(String value) {
    int hash = 0;

    for (final codeUnit in value.codeUnits) {
      hash = (hash * 31 + codeUnit) & 0x7fffffff;
    }

    return hash == 0 ? 1 : hash;
  }

  // =====================================================
  // SHOW IMMEDIATE NOTIFICATION
  // =====================================================

  Future<bool> showDeadlineReminder({
    required String notificationKey,
    required String taskTitle,
    required int daysBefore,
  }) async {
    try {
      await initialize();

      const title = 'Pengingat Deadline';

      final body = daysBefore == 0
          ? 'Deadline tugas "$taskTitle" kurang dari 24 jam lagi.'
          : 'Deadline tugas "$taskTitle" tersisa $daysBefore hari.';

      if (kIsWeb) {
        final webPlugin = _webPlugin;

        if (webPlugin == null ||
            webPlugin.permissionStatus != WebNotificationPermission.granted) {
          return false;
        }

        await webPlugin.show(
          id: _createNotificationId(notificationKey),
          title: title,
          body: body,
          notificationDetails: const WebNotificationDetails(
            requireInteraction: true,
          ),
        );

        return true;
      }

      if (!await isPermissionGranted()) {
        debugPrint('Izin notifikasi belum diberikan.');
        return false;
      }

      await _notifications.show(
        id: _createNotificationId(notificationKey),
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'deadline_reminders',
            'Pengingat Deadline',
            channelDescription: 'Pengingat deadline tugas mahasiswa.',
            importance: Importance.max,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );

      debugPrint('Notifikasi langsung berhasil ditampilkan.');

      return true;
    } catch (error, stackTrace) {
      debugPrint('Show notification error: $error');
      debugPrint('$stackTrace');
      return false;
    }
  }

  // =====================================================
  // SCHEDULE DEADLINE REMINDERS
  // H-3, H-2, H-1, H-0
  // =====================================================

  Future<void> scheduleDeadlineReminders({
    required String taskId,
    required String taskTitle,
    required DateTime deadline,
  }) async {
    await initialize();

    if (kIsWeb) return;

    final localDeadline = deadline.toLocal();
    final now = tz.TZDateTime.now(tz.local);

    await cancelDeadlineReminders(taskId);

    final reminderDays = [3, 2, 1];

    for (final daysBefore in reminderDays) {
      final reminderDate = DateTime(
        localDeadline.year,
        localDeadline.month,
        localDeadline.day,
      ).subtract(Duration(days: daysBefore));

      final scheduledDate = tz.TZDateTime(
        tz.local,
        reminderDate.year,
        reminderDate.month,
        reminderDate.day,
        9,
      );

      if (!scheduledDate.isAfter(now)) continue;

      await _scheduleNativeNotification(
        notificationKey: '${taskId}_H$daysBefore',
        title: 'Pengingat Deadline',
        body: 'Tugas "$taskTitle" tersisa $daysBefore hari.',
        scheduledDate: scheduledDate,
      );

      debugPrint('Pengingat H-$daysBefore: $scheduledDate');
    }

    // H-0: 24 jam sebelum deadline.
    final finalReminderTime = localDeadline.subtract(const Duration(hours: 24));

    final finalScheduledDate = tz.TZDateTime.from(finalReminderTime, tz.local);

    if (finalScheduledDate.isAfter(now)) {
      await _scheduleNativeNotification(
        notificationKey: '${taskId}_H0',
        title: 'Pengingat Deadline',
        body: 'Deadline tugas "$taskTitle" kurang dari 24 jam lagi.',
        scheduledDate: finalScheduledDate,
      );

      debugPrint('Pengingat H-0: $finalScheduledDate');
    }
  }

  // =====================================================
  // SCHEDULE NATIVE NOTIFICATION
  // =====================================================

  Future<void> _scheduleNativeNotification({
    required String notificationKey,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
  }) async {
    await _notifications.zonedSchedule(
      id: _createNotificationId(notificationKey),
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'deadline_reminders',
          'Pengingat Deadline',
          channelDescription: 'Pengingat deadline tugas mahasiswa.',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  // =====================================================
  // CANCEL DEADLINE REMINDERS
  // =====================================================

  Future<void> cancelDeadlineReminders(String taskId) async {
    if (kIsWeb) return;

    for (final daysBefore in [3, 2, 1, 0]) {
      await _notifications.cancel(
        id: _createNotificationId('${taskId}_H$daysBefore'),
      );
    }

    debugPrint('Pengingat tugas dibatalkan: $taskId');
  }

  // =====================================================
  // CANCEL ALL NOTIFICATIONS
  // =====================================================

  Future<void> cancelAllNotifications() async {
    if (kIsWeb) {
      await _webPlugin?.cancelAll();
      return;
    }

    await _notifications.cancelAll();

    debugPrint('Semua notifikasi berhasil dibatalkan.');
  }
}
