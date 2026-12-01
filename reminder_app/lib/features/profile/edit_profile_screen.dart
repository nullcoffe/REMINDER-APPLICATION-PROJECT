

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_sizes.dart';
import '../../services/local_profile_image_service.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() =>
      _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  final User? _user = FirebaseAuth.instance.currentUser;
  final ImagePicker _imagePicker = ImagePicker();

  Uint8List? _savedAvatarBytes;
  Uint8List? _selectedAvatarBytes;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPickingImage = false;
  bool _removeAvatarOnSave = false;

  static const int _maxImageSize = 1024 * 1024;

  @override
  void initState() {
    super.initState();

    _loadUserData();

    if (!kIsWeb) {
      _recoverLostImage();
    }
  }

  // =====================================================
  // MEMUAT DATA PROFIL
  // =====================================================

  Future<void> _loadUserData() async {
    if (_user == null) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
      return;
    }

    _emailController.text = _user.email ?? '';

    try {
      final document = await FirebaseFirestore.instance
          .collection('users')
          .doc(_user.uid)
          .get();

      final data = document.data() ?? {};

      final savedName =
          data['displayName']?.toString().trim() ?? '';

      final avatarBytes =
          await LocalProfileImageService.loadAvatar(_user.uid);

      if (!mounted) return;

      setState(() {
        _nameController.text = savedName.isNotEmpty
            ? savedName
            : _user.displayName ?? '';

        _savedAvatarBytes = avatarBytes;
      });
    } catch (error) {
      debugPrint('Gagal memuat profil: $error');

      if (mounted) {
        _showMessage('Gagal memuat profil: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // =====================================================
  // MEMULIHKAN FOTO YANG TERPUTUS DI ANDROID
  // =====================================================

  Future<void> _recoverLostImage() async {
    try {
      final response =
          await _imagePicker.retrieveLostData();

      if (response.isEmpty) return;

      final files = response.files;

      if (files != null && files.isNotEmpty) {
        await _setSelectedImage(files.first);
      } else if (response.exception != null) {
        throw response.exception!;
      }
    } catch (error) {
      debugPrint('Gagal memulihkan foto: $error');
    }
  }

  // =====================================================
  // MEMILIH FOTO DARI GALERI
  // =====================================================

  Future<void> _pickProfileImage() async {
    if (_isSaving || _isPickingImage) return;

    setState(() => _isPickingImage = true);

    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 75,
        requestFullMetadata: false,
      );

      if (image == null) return;

      await _setSelectedImage(image);
    } catch (error) {
      if (mounted) {
        _showMessage('Gagal memilih foto: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _isPickingImage = false);
      }
    }
  }

  // =====================================================
  // MEMPROSES FOTO TERPILIH
  // =====================================================

  Future<void> _setSelectedImage(XFile image) async {
    final bytes = await image.readAsBytes();

    if (bytes.isEmpty) {
      throw Exception('File foto kosong.');
    }

    if (bytes.length > _maxImageSize) {
      if (mounted) {
        _showMessage(
          'Ukuran foto setelah diproses maksimal 1 MB. '
          'Silakan pilih foto yang lebih kecil.',
        );
      }
      return;
    }

    if (!mounted) return;

    setState(() {
      _selectedAvatarBytes = bytes;
      _removeAvatarOnSave = false;
    });
  }

  // =====================================================
  // MENGHAPUS FOTO
  // =====================================================

  void _removeProfileImage() {
    setState(() {
      _selectedAvatarBytes = null;
      _removeAvatarOnSave = true;
    });
  }

  // =====================================================
  // SIMPAN PROFIL
  // =====================================================

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (_user == null) {
      _showMessage('Pengguna belum login.');
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() => _isSaving = true);

    try {
      // Simpan foto ke penyimpanan lokal.
      if (_selectedAvatarBytes != null) {
        await LocalProfileImageService.saveAvatar(
          _user.uid,
          _selectedAvatarBytes!,
        );
      } else if (_removeAvatarOnSave) {
        await LocalProfileImageService.removeAvatar(
          _user.uid,
        );
      }

      // Simpan nama ke Firestore.
      final newName = _nameController.text.trim();

      await FirebaseFirestore.instance
          .collection('users')
          .doc(_user.uid)
          .set({
        'displayName': newName,
        'email': _user.email,
        'uid': _user.uid,
        'updatedAt': Timestamp.now(),
      }, SetOptions(merge: true));

      // Sinkronisasi nama Firebase Authentication.
      if (newName != _user.displayName) {
        await _user.updateDisplayName(newName);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      debugPrint('Gagal menyimpan profil: $error');

      if (mounted) {
        _showMessage('Gagal menyimpan profil: $error');
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  // =====================================================
  // PESAN
  // =====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // =====================================================
  // FOTO DEFAULT
  // =====================================================

  Widget _defaultAvatar(ColorScheme cs) {
    return Container(
      width: 112,
      height: 112,
      color: cs.primary.withValues(alpha: 0.12),
      child: Icon(
        Icons.person,
        size: 60,
        color: cs.primary,
      ),
    );
  }

  // =====================================================
  // TAMPILAN FOTO PROFIL
  // =====================================================

  Widget _buildProfileAvatar(ColorScheme cs) {
    final avatarBytes = _selectedAvatarBytes ??
        (_removeAvatarOnSave ? null : _savedAvatarBytes);

    final hasAvatar = avatarBytes != null;

    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: cs.primary,
                  width: 2,
                ),
              ),
              child: ClipOval(
                child: hasAvatar
                    ? Image.memory(
                        avatarBytes,
                        width: 112,
                        height: 112,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            _defaultAvatar(cs),
                      )
                    : _defaultAvatar(cs),
              ),
            ),

            Positioned(
              right: 0,
              bottom: 0,
              child: Material(
                color: cs.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _isSaving || _isPickingImage
                      ? null
                      : _pickProfileImage,
                  child: Padding(
                    padding: const EdgeInsets.all(9),
                    child: _isPickingImage
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cs.onPrimary,
                            ),
                          )
                        : Icon(
                            Icons.camera_alt_outlined,
                            color: cs.onPrimary,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        OutlinedButton.icon(
          onPressed: _isSaving || _isPickingImage
              ? null
              : _pickProfileImage,
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Pilih Foto dari Galeri'),
        ),

        if (hasAvatar || _savedAvatarBytes != null) ...[
          TextButton.icon(
            onPressed: _isSaving
                ? null
                : _removeProfileImage,
            icon: const Icon(Icons.delete_outline),
            label: const Text('Hapus Foto Profil'),
            style: TextButton.styleFrom(
              foregroundColor: cs.error,
            ),
          ),
        ],

        Text(
          'Format foto: JPG, PNG, WEBP. Maksimal 1 MB.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // =====================================================
  // DISPOSE
  // =====================================================

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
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
        title: const Text('Edit Profil'),
        backgroundColor: cs.surface,
        foregroundColor: cs.onSurface,
        elevation: 0,
      ),

      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(
                AppSizes.pagePadding,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: _buildProfileAvatar(cs),
                    ),

                    const SizedBox(height: 28),

                    TextFormField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'Nama Lengkap',
                        hintText: 'Masukkan nama lengkap',
                        prefixIcon: Icon(
                          Icons.person_outline,
                          color: cs.primary,
                        ),
                        filled: true,
                        fillColor: cs.surface,
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: cs.outline,
                          ),
                        ),
                      ),
                      validator: (value) {
                        if (value == null ||
                            value.trim().isEmpty) {
                          return 'Nama tidak boleh kosong';
                        }
                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    TextFormField(
                      controller: _emailController,
                      enabled: false,
                      decoration: InputDecoration(
                        labelText: 'Email',
                        hintText:
                            'Email tidak dapat diubah di sini',
                        prefixIcon: Icon(
                          Icons.email_outlined,
                          color: cs.primary,
                        ),
                        filled: true,
                        fillColor:
                            cs.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: cs.outline,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    ElevatedButton(
                      onPressed: _isSaving || _isPickingImage
                          ? null
                          : _saveProfile,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cs.primary,
                        foregroundColor: cs.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Text('Simpan Perubahan'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
