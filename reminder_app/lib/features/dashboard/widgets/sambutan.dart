
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/neu_card.dart';
import '../../../services/local_profile_image_service.dart';

class GreetingCard extends StatefulWidget {
  const GreetingCard({super.key});

  @override
  State<GreetingCard> createState() => _GreetingCardState();
}

class _GreetingCardState extends State<GreetingCard> {
  Uint8List? _avatarBytes;

  @override
  void initState() {
    super.initState();

    LocalProfileImageService.avatarRevision.addListener(
      _handleAvatarChanged,
    );

    _loadAvatar();
  }

  // =====================================================
  // MEMUAT FOTO LOKAL
  // =====================================================

  Future<void> _loadAvatar() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (mounted) {
        setState(() => _avatarBytes = null);
      }
      return;
    }

    try {
      final bytes =
          await LocalProfileImageService.loadAvatar(user.uid);

      if (!mounted) return;

      setState(() {
        _avatarBytes = bytes;
      });
    } catch (error) {
      debugPrint('Gagal memuat foto Dashboard: $error');
    }
  }

  // Dipanggil ketika foto lokal diperbarui.
  void _handleAvatarChanged() {
    _loadAvatar();
  }

  @override
  void dispose() {
    LocalProfileImageService.avatarRevision.removeListener(
      _handleAvatarChanged,
    );

    super.dispose();
  }

  // =====================================================
  // FOTO DEFAULT
  // =====================================================

  Widget _defaultAvatar(ColorScheme cs) {
    return Container(
      color: cs.surfaceContainerHighest,
      child: Icon(
        Icons.person,
        size: 35,
        color: cs.primary,
      ),
    );
  }

  // =====================================================
  // KARTU SAPAAN
  // =====================================================

  Widget _buildCard(
    BuildContext context,
    String displayName,
  ) {
    final cs = Theme.of(context).colorScheme;

    return NeuCard(
      padding: const EdgeInsets.all(AppSizes.spaceL),

      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Halo, $displayName! 👋',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: cs.onSurface,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 4),

                Text(
                  'Semangat tuntaskan kuliah! '
                  'Urusan tugas ntar diingetin '
                  'sama zilla-chan ya....',

                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: AppSizes.fontSizeSmall,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // ===========================================
          // FOTO PROFIL LOKAL
          // ===========================================

          Container(
            width: 60,
            height: 60,

            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: cs.primary,
                width: 2,
              ),
            ),

            child: ClipOval(
              child: _avatarBytes != null
                  ? Image.memory(
                      _avatarBytes!,
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,

                      errorBuilder: (_, _, _) {
                        return _defaultAvatar(cs);
                      },
                    )
                  : _defaultAvatar(cs),
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return _buildCard(context, 'Mahasiswa');
    }

    return StreamBuilder<
        DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),

      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? {};

        final firestoreName =
            data['displayName']?.toString().trim() ?? '';

        final authName =
            user.displayName?.trim() ?? '';

        final displayName = firestoreName.isNotEmpty
            ? firestoreName
            : authName.isNotEmpty
                ? authName
                : 'Mahasiswa';
 
        return _buildCard(
          context,
          displayName,
        );
      },
    );
  }
}