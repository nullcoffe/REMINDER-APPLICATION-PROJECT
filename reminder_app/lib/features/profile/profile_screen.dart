
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../app/routes/app_routes.dart';
import '../../services/local_profile_image_service.dart';
import 'widgets/settings_tile.dart';
import 'widgets/logout_helper.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() =>
      _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String _displayName = 'Nama Pengguna';
  String _email = 'email@example.com';

  Uint8List? _avatarBytes;

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  // =====================================================
  // MEMUAT DATA PENGGUNA
  // =====================================================

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      final data = doc.data() ?? {};

      final localAvatar =
          await LocalProfileImageService.loadAvatar(
        user.uid,
      );

      final firestoreName =
          data['displayName']?.toString().trim() ?? '';

      final authName =
          user.displayName?.trim() ?? '';

      if (!mounted) return;

      setState(() {
        _displayName = firestoreName.isNotEmpty
            ? firestoreName
            : authName.isNotEmpty
                ? authName
                : 'Nama Pengguna';

        _email = user.email ?? 'email@example.com';

        _avatarBytes = localAvatar;
      });
    } catch (error) {
      debugPrint('Gagal memuat data user: $error');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // =====================================================
  // MEMBUKA HALAMAN EDIT PROFIL
  // =====================================================

  Future<void> _openEditProfile() async {
    final result = await Navigator.pushNamed(
      context,
      AppRoutes.editProfile,
    );

    if (!mounted) return;

    if (result == true) {
      await _loadUserData();
    }
  }

  // =====================================================
  // FOTO PROFIL
  // =====================================================

  Widget _buildAvatar(ColorScheme cs) {
    return CircleAvatar(
      radius: 42,
      backgroundColor: cs.primary.withValues(alpha: 0.12),

      backgroundImage: _avatarBytes != null
          ? MemoryImage(_avatarBytes!)
          : null,

      child: _avatarBytes == null
          ? Icon(
              Icons.person,
              size: 46,
              color: cs.primary,
            )
          : null,
    );
  }

  // =====================================================
  // BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: cs.surface,

      appBar: AppBar(
  backgroundColor: cs.surface,
  elevation: 0,

  foregroundColor: cs.onSurface,

  iconTheme: IconThemeData(
    color: cs.onSurface,
  ),

  title: Text(
    'Profil',
    style: TextStyle(
      color: cs.onSurface,
      fontSize: 20,
      fontWeight: FontWeight.w600,
    ),
  ),
),

      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : ListView(
              padding: const EdgeInsets.all(16),

              children: [
                // =========================================
                // KARTU PROFIL
                // =========================================

                Container(
                  padding: const EdgeInsets.all(20),

                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: cs.outline,
                    ),
                  ),

                  child: Column(
                    children: [
                      _buildAvatar(cs),

                      const SizedBox(height: 12),

                      Text(
                        _displayName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: cs.onSurface,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        _email,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                        ),
                      ),

                      const SizedBox(height: 16),

                      OutlinedButton.icon(
                        onPressed: _openEditProfile,
                        icon: const Icon(
                          Icons.edit_outlined,
                        ),
                        label: const Text('Edit Profil'),

                        style: OutlinedButton.styleFrom(
                          foregroundColor: cs.primary,
                          side: BorderSide(
                            color: cs.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // =========================================
                // AKUN
                // =========================================

                Text(
                  'Akun',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),

                const SizedBox(height: 12),

                SettingTile(
                  icon: Icons.person_outline,
                  title: 'Informasi Akun',
                  subtitle: 'Kelola nama dan email',
                  onTap: _openEditProfile,
                ),

                SettingTile(
                  icon: Icons.lock_outline,
                  title: 'Kata Sandi',
                  subtitle: 'Ubah kata sandi akun',
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.changePassword,
                    );
                  },
                ),

                const SizedBox(height: 16),

                // =========================================
                // PREFERENSI
                // =========================================

                Text(
                  'Preferensi',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: cs.onSurface,
                  ),
                ),

                const SizedBox(height: 12),

                SettingTile(
                  icon: Icons.notifications_outlined,
                  title: 'Notifikasi',
                  subtitle: 'Pengingat tugas dan deadline',
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.notificationSettings,
                    );
                  },
                ),

                SettingTile(
                  icon: Icons.palette_outlined,
                  title: 'Tema Aplikasi',
                  subtitle: 'Atur tampilan aplikasi',
                  onTap: () {
                    Navigator.pushNamed(
                      context,
                      AppRoutes.themeSettings,
                      arguments: {
                        'themeMode':
                            Theme.of(context).brightness ==
                                    Brightness.dark
                                ? ThemeMode.dark
                                : ThemeMode.light,

                        'onThemeChanged': (ThemeMode mode) {
                          // Callback ditangani oleh parent.
                        },
                      },
                    );
                  },
                ),

                SettingTile(
                  icon: Icons.info_outline,
                  title: 'Tentang TaskZilla',
                  subtitle: 'Informasi aplikasi',
                  onTap: () {
                    showAboutDialog(
                      context: context,
                      applicationName: 'TaskZilla',
                      applicationVersion: '1.0.0',
                      applicationLegalese:
                          'Aplikasi pengelola tugas mahasiswa.',
                    );
                  },
                ),

                const SizedBox(height: 24),

                // =========================================
                // LOGOUT
                // =========================================

                OutlinedButton.icon(
                  onPressed: () {
                    showDialog<void>(
                      context: context,

                      builder: (dialogContext) {
                        return AlertDialog(
                          backgroundColor: cs.surface,

                          title: const Text('Keluar Akun'),

                          content: const Text(
                            'Apakah kamu yakin ingin keluar dari akun?',
                          ),

                          actions: [
                            TextButton(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                              },
                              child: const Text('Batal'),
                            ),

                            FilledButton(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                jalankanLogout(context);
                              },
                              child: const Text('Keluar'),
                            ),
                          ],
                        );
                      },
                    );
                  },

                  icon: const Icon(Icons.logout),
                  label: const Text('Keluar Akun'),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: cs.error,
                    side: BorderSide(
                      color: cs.error,
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                    ),
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
    );
  }
}
