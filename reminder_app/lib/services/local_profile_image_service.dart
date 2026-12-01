
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalProfileImageService {
  LocalProfileImageService._();

  static const String _keyPrefix = 'taskzilla_avatar_';

  // Memicu pembaruan foto di halaman lain.
  static final ValueNotifier<int> avatarRevision =
      ValueNotifier<int>(0);

  static String _getKey(String uid) {
    return '$_keyPrefix$uid';
  }

  // =====================================================
  // MEMUAT FOTO PROFIL
  // =====================================================

  static Future<Uint8List?> loadAvatar(String uid) async {
    final prefs = await SharedPreferences.getInstance();

    final encoded = prefs.getString(_getKey(uid));

    if (encoded == null || encoded.isEmpty) {
      return null;
    }

    try {
      return Uint8List.fromList(
        base64Decode(encoded),
      );
    } catch (error) {
      debugPrint('Gagal membaca foto profil: $error');

      await prefs.remove(_getKey(uid));

      return null;
    }
  }

  // =====================================================
  // MENYIMPAN FOTO PROFIL
  // =====================================================

  static Future<void> saveAvatar(
    String uid,
    Uint8List bytes,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final encoded = base64Encode(bytes);

    try {
      final success = await prefs.setString(
        _getKey(uid),
        encoded,
      );

      if (!success) {
        throw Exception(
          'Penyimpanan foto profil gagal.',
        );
      }

      avatarRevision.value++;
    } catch (error) {
      debugPrint('Gagal menyimpan foto: $error');

      throw Exception(
        'Penyimpanan lokal penuh atau tidak tersedia.',
      );
    }
  }

  // =====================================================
  // MENGHAPUS FOTO PROFIL
  // =====================================================

  static Future<void> removeAvatar(String uid) async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.remove(_getKey(uid));

    avatarRevision.value++;
  }
}