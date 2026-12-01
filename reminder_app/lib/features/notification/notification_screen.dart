
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../app/routes/app_routes.dart';
import '../../services/notification_service.dart';
import '../../services/local_notification.dart';
import '../../services/task_service.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  // =====================================================
  // MENGAMBIL WAKTU NOTIFIKASI
  // =====================================================

  DateTime _getNotificationDate(
    Map<String, dynamic> data,
  ) {
    final createdAt = data['createdAt'];

    if (createdAt is Timestamp) {
      return createdAt.toDate().toLocal();
    }

    final scheduledAt = data['scheduledAt'];

    if (scheduledAt is Timestamp) {
      return scheduledAt.toDate().toLocal();
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  // =====================================================
  // FORMAT TANGGAL
  // =====================================================

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$day/$month/$year $hour:$minute';
  }

  // =====================================================
  // BUKA DETAIL TUGAS DARI NOTIFIKASI
  // =====================================================

  Future<void> _openTaskFromNotification({
    required BuildContext context,
    required String userId,
    required String notificationId,
    required String taskId,
    required bool isRead,
    required NotificationService notificationService,
    required TaskService taskService,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    if (taskId.trim().isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'ID tugas tidak ditemukan pada notifikasi.',
          ),
        ),
      );
      return;
    }

    try {
      // Ambil tugas berdasarkan taskId.
      final task = await taskService.getTaskById(taskId);

      if (!context.mounted) return;

      // Tandai notifikasi sudah dibaca.
      if (!isRead) {
        await notificationService.markAsRead(
          userId: userId,
          notificationId: notificationId,
        );
      }

      if (!context.mounted) return;

      // Navigasi menuju detail tugas.
      navigator.pushNamed(
        AppRoutes.taskDetail,
        arguments: task,
      );
    } catch (error, stackTrace) {
      debugPrint('Gagal membuka detail tugas: $error');
      debugPrint('$stackTrace');

      if (!context.mounted) return;

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka tugas: $error',
          ),
          backgroundColor:
              Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  // =====================================================
  // KONFIRMASI HAPUS NOTIFIKASI
  // =====================================================

  Future<void> _confirmAndDeleteNotification({
    required BuildContext context,
    required String userId,
    required String notificationId,
    required NotificationService notificationService,
  }) async {
    final messenger = ScaffoldMessenger.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Notifikasi?'),
          content: const Text(
            'Notifikasi ini akan dihapus dari daftar. '
            'Tugas yang terkait tidak akan ikut terhapus.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) {
      return;
    }

    try {
      await notificationService.deleteNotification(
        userId: userId,
        notificationId: notificationId,
      );

      if (!context.mounted) return;

      messenger.showSnackBar(
        const SnackBar(
          content: Text('Notifikasi berhasil dihapus.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error, stackTrace) {
      debugPrint('Gagal menghapus notifikasi: $error');
      debugPrint('$stackTrace');

      if (!context.mounted) return;

      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Gagal menghapus notifikasi: $error',
          ),
          backgroundColor:
              Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  // =====================================================
  // BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final user = FirebaseAuth.instance.currentUser;

    final notificationService = NotificationService();
    final taskService = TaskService();

    final localNotificationService =
        LocalNotificationService();

    // ===================================================
    // VALIDASI LOGIN
    // ===================================================

    if (user == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Notifikasi'),
        ),
        body: const Center(
          child: Text(
            'Silakan login untuk melihat notifikasi.',
          ),
        ),
      );
    }

    // ===================================================
    // HALAMAN NOTIFIKASI
    // ===================================================

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          // -----------------------------------------------
          // AKTIVASI IZIN NOTIFIKASI
          // -----------------------------------------------

          IconButton(
            tooltip: 'Aktifkan Notifikasi',
            icon: const Icon(
              Icons.notifications_active_outlined,
            ),
            onPressed: () async {
              try {
                final granted =
                    await localNotificationService
                        .requestPermission();

                if (!context.mounted) return;

                if (!granted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Izin notifikasi belum diberikan. '
                        'Periksa pengaturan situs Chrome.',
                      ),
                    ),
                  );
                  return;
                }

                final createdCount =
                    await notificationService
                        .checkAndCreateDueReminders(
                  userId: user.uid,
                );

                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Notifikasi berhasil diaktifkan. '
                      'Pengingat baru: $createdCount.',
                    ),
                  ),
                );
              } catch (error, stackTrace) {
                debugPrint(
                  'Gagal mengaktifkan notifikasi: $error',
                );
                debugPrint('$stackTrace');

                if (!context.mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Gagal mengaktifkan notifikasi: $error',
                    ),
                    backgroundColor: colorScheme.error,
                  ),
                );
              }
            },
          ),

          // -----------------------------------------------
          // JUMLAH NOTIFIKASI BELUM DIBACA
          // -----------------------------------------------

          StreamBuilder<int>(
            stream: notificationService.getUnreadCount(
              user.uid,
            ),
            builder: (context, snapshot) {
              final unreadCount = snapshot.data ?? 0;

              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    'Belum dibaca: $unreadCount',
                    style: TextStyle(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),

      // =================================================
      // DAFTAR NOTIFIKASI
      // =================================================

      body: StreamBuilder<
          QuerySnapshot<Map<String, dynamic>>>(
        stream: notificationService.getNotifications(
          user.uid,
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            debugPrint(
              'Gagal mengambil notifikasi: ${snapshot.error}',
            );

            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 56,
                      color: colorScheme.error,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Gagal memuat notifikasi.',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Periksa koneksi internet dan '
                      'Firestore Security Rules.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          // -----------------------------------------------
          // FILTER NOTIFIKASI
          // -----------------------------------------------

          final notifications =
              snapshot.data?.docs.where((document) {
                    final data = document.data();

                    return data['isObsolete'] != true &&
                        data['isDeleted'] != true;
                  }).toList() ??
                  [];

          // Notifikasi terbaru ditampilkan paling atas.
          notifications.sort((a, b) {
            final dateA =
                _getNotificationDate(a.data());

            final dateB =
                _getNotificationDate(b.data());

            return dateB.compareTo(dateA);
          });

          // -----------------------------------------------
          // EMPTY STATE
          // -----------------------------------------------

          if (notifications.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.notifications_none,
                      size: 64,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Belum ada notifikasi',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pengingat tugas dan deadline kamu '
                      'akan muncul di sini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () async {
                        try {
                          final createdCount =
                              await notificationService
                                  .checkAndCreateDueReminders(
                            userId: user.uid,
                          );

                          if (!context.mounted) return;

                          ScaffoldMessenger.of(context)
                              .showSnackBar(
                            SnackBar(
                              content: Text(
                                'Pemeriksaan selesai. '
                                'Pengingat baru: $createdCount.',
                              ),
                            ),
                          );
                        } catch (error) {
                          if (!context.mounted) return;

                          ScaffoldMessenger.of(context)
                              .showSnackBar(
                            SnackBar(
                              content: Text(
                                'Gagal memeriksa deadline: $error',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Periksa Deadline'),
                    ),
                  ],
                ),
              ),
            );
          }

          // -----------------------------------------------
          // LIST NOTIFIKASI
          // -----------------------------------------------

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final document = notifications[index];
              final data = document.data();

              final title =
                  data['title']?.toString() ??
                  'Pengingat Tugas';

              final message =
                  data['message']?.toString() ??
                  'Ada pengingat tugas untuk kamu.';

              final isRead = data['isRead'] == true;

              final notificationDate =
                  _getNotificationDate(data);

              final dateText =
                  notificationDate.year == 1970
                      ? ''
                      : _formatDate(notificationDate);

              final taskTitle =
                  data['taskTitle']?.toString();

              final reminderType =
                  data['reminderType']?.toString();

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: isRead
                    ? colorScheme.surface
                    : colorScheme.primaryContainer,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),

                  leading: CircleAvatar(
                    backgroundColor: isRead
                        ? colorScheme.surfaceContainerHighest
                        : colorScheme.primary,
                    child: Icon(
                      isRead
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                      color: isRead
                          ? colorScheme.onSurfaceVariant
                          : colorScheme.onPrimary,
                    ),
                  ),

                  title: Text(
                    title,
                    style: TextStyle(
                      fontWeight: isRead
                          ? FontWeight.normal
                          : FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),

                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          message,
                          style: TextStyle(
                            color: colorScheme.onSurface,
                          ),
                        ),

                        if (taskTitle != null &&
                            taskTitle.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Tugas: $taskTitle',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],

                        if (reminderType != null &&
                            reminderType.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Pengingat: $reminderType',
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                        if (dateText.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            dateText,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  // ---------------------------------------
                  // STATUS DAN HAPUS
                  // ---------------------------------------

                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isRead
                            ? Icons.check_circle
                            : Icons.circle,
                        size: isRead ? 20 : 12,
                        color: isRead
                            ? colorScheme.onSurfaceVariant
                            : colorScheme.primary,
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Hapus notifikasi',
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.delete_outline,
                          color: colorScheme.error,
                        ),
                        onPressed: () {
                          _confirmAndDeleteNotification(
                            context: context,
                            userId: user.uid,
                            notificationId: document.id,
                            notificationService:
                                notificationService,
                          );
                        },
                      ),
                    ],
                  ),

                  // ---------------------------------------
                  // KLIK NOTIFIKASI MENUJU DETAIL TUGAS
                  // ---------------------------------------

                  onTap: () {
                    _openTaskFromNotification(
                      context: context,
                      userId: user.uid,
                      notificationId: document.id,
                      taskId:
                          data['taskId']?.toString() ?? '',
                      isRead: isRead,
                      notificationService:
                          notificationService,
                      taskService: taskService,
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
