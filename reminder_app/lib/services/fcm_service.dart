import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class FcmService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  // =====================================================
  // REQUEST PERMISSION
  // =====================================================

  Future<NotificationSettings> requestPermission() async {
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    // Mengatur tampilan notifikasi ketika aplikasi aktif di iOS.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    }

    debugPrint('Notification permission: ${settings.authorizationStatus}');

    return settings;
  }

  // =====================================================
  // GET APNS TOKEN
  // =====================================================

  Future<String?> getApnsToken() async {
    try {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
        return null;
      }

      String? apnsToken;

      // Menunggu APNs token tersedia sebelum meminta FCM token.
      for (int attempt = 0; attempt < 10; attempt++) {
        apnsToken = await _messaging.getAPNSToken();

        if (apnsToken != null) {
          debugPrint('APNs token berhasil diperoleh.');
          return apnsToken;
        }

        await Future.delayed(const Duration(seconds: 1));
      }

      debugPrint('APNs token belum tersedia.');
      return null;
    } catch (error) {
      debugPrint('Gagal mengambil APNs token: $error');
      return null;
    }
  }

  // =====================================================
  // GET FCM TOKEN
  // =====================================================

  Future<String?> getToken() async {
    try {
      // iOS membutuhkan APNs token sebelum mengambil FCM token.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final apnsToken = await getApnsToken();

        if (apnsToken == null) {
          debugPrint(
            'FCM token tidak diambil karena APNs token belum tersedia.',
          );

          return null;
        }
      }

      final token = await _messaging.getToken();

      if (token != null) {
        debugPrint('FCM token berhasil diperoleh.');
      } else {
        debugPrint('FCM token belum tersedia.');
      }

      return token;
    } catch (error) {
      debugPrint('Gagal mengambil token FCM: $error');
      return null;
    }
  }

  // =====================================================
  // LISTEN FOREGROUND MESSAGES
  // =====================================================

  void listenForegroundMessages() {
    FirebaseMessaging.onMessage.listen(
      (RemoteMessage message) {
        debugPrint('Notifikasi diterima saat aplikasi aktif.');

        if (message.notification != null) {
          debugPrint('Judul: ${message.notification!.title}');

          debugPrint('Isi: ${message.notification!.body}');
        }

        debugPrint('Data notifikasi: ${message.data}');
      },
      onError: (error) {
        debugPrint('Foreground message error: $error');
      },
    );
  }

  // =====================================================
  // LISTEN NOTIFICATION OPENED APP
  // =====================================================

  void listenNotificationOpenedApp() {
    FirebaseMessaging.onMessageOpenedApp.listen(
      (RemoteMessage message) {
        debugPrint('Pengguna membuka notifikasi.');

        debugPrint('Data notifikasi: ${message.data}');
      },
      onError: (error) {
        debugPrint('Notification opened error: $error');
      },
    );
  }

  // =====================================================
  // INITIAL MESSAGE
  // =====================================================

  Future<RemoteMessage?> getInitialMessage() async {
    try {
      final message = await _messaging.getInitialMessage();

      if (message != null) {
        debugPrint('Aplikasi dibuka melalui notifikasi.');

        debugPrint('Data notifikasi: ${message.data}');
      }

      return message;
    } catch (error) {
      debugPrint('Gagal mengambil initial message: $error');

      return null;
    }
  }

  // =====================================================
  // TOKEN REFRESH
  // =====================================================

  Stream<String> get onTokenRefresh {
    return _messaging.onTokenRefresh;
  }
}
