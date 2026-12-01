import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'local_notification.dart';

class NotificationService with WidgetsBindingObserver {
  // =====================================================
  // SINGLETON
  // =====================================================

  static final NotificationService _instance = NotificationService._internal();

  factory NotificationService() => _instance;

  NotificationService._internal() {
    WidgetsBinding.instance.addObserver(this);

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (user) {
        if (user != null) {
          unawaited(_runAutomaticCheck(user.uid));
        }
      },
      onError: (error) {
        debugPrint('Auth notification error: $error');
      },
    );

    _periodicTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        unawaited(_runAutomaticCheck(user.uid));
      }
    });
  }

  // =====================================================
  // DEPENDENCIES
  // =====================================================

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final LocalNotificationService _localNotificationService =
      LocalNotificationService();

  StreamSubscription<User?>? _authSubscription;

  Timer? _periodicTimer;

  bool _isCheckingDeadline = false;

  String? _pendingUserId;

  static final Set<String> _processingNotificationIds = {};

  // Menyimpan konfigurasi jadwal yang sudah diproses
  // selama aplikasi masih berjalan.
  final Map<String, String> _scheduledTaskSignatures = {};

  // =====================================================
  // FIRESTORE COLLECTION
  // users/{userId}/notifications
  // =====================================================

  CollectionReference<Map<String, dynamic>> _userNotifications(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications');
  }

  // =====================================================
  // GET NOTIFICATIONS
  // =====================================================

  Stream<QuerySnapshot<Map<String, dynamic>>> getNotifications(String userId) {
    return _userNotifications(userId).snapshots();
  }

  // =====================================================
  // GET UNREAD COUNT
  // =====================================================

  Stream<int> getUnreadCount(String userId) {
    return _userNotifications(userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.where((document) {
            final data = document.data();

            return data['isObsolete'] != true && data['isDeleted'] != true;
          }).length;
        });
  }

  // =====================================================
  // CHECK TASK STATUS
  // =====================================================

  bool _isCompleted(Map<String, dynamic> taskData) {
    final status = (taskData['status'] ?? 'pending')
        .toString()
        .trim()
        .toLowerCase();

    return ['done', 'completed', 'selesai'].contains(status);
  }

  // =====================================================
  // AUTOMATIC CHECK
  // =====================================================

  Future<void> _runAutomaticCheck(String userId) async {
    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      return;
    }

    try {
      final count = await checkAndCreateDueReminders(userId: userId);

      debugPrint(
        'Pemeriksaan otomatis selesai. '
        'Notifikasi baru: $count',
      );
    } catch (error, stackTrace) {
      debugPrint('Automatic check error: $error');
      debugPrint('$stackTrace');
    }
  }

  // =====================================================
  // APPLICATION LIFECYCLE
  // =====================================================

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final user = FirebaseAuth.instance.currentUser;

      if (user != null) {
        unawaited(_runAutomaticCheck(user.uid));
      }
    }
  }

  // =====================================================
  // NORMALIZE DEADLINE
  // =====================================================

  DateTime _effectiveDeadline(Timestamp timestamp) {
    final deadline = timestamp.toDate().toLocal();

    final isDateOnly =
        deadline.hour == 0 &&
        deadline.minute == 0 &&
        deadline.second == 0 &&
        deadline.millisecond == 0 &&
        deadline.microsecond == 0;

    if (isDateOnly) {
      return DateTime(
        deadline.year,
        deadline.month,
        deadline.day,
        23,
        59,
        59,
        999,
      );
    }

    return deadline;
  }

  // =====================================================
  // SYNC LOCAL NOTIFICATION SCHEDULES
  // =====================================================

  Future<void> _syncLocalSchedule({
    required String taskId,
    required String taskTitle,
    required DateTime deadline,
    required bool permissionGranted,
    required DateTime now,
  }) async {
    if (kIsWeb) return;

    final deadlineSignature = '${deadline.millisecondsSinceEpoch}|$taskTitle';

    if (!permissionGranted) {
      _scheduledTaskSignatures.remove(taskId);
      return;
    }

    if (!deadline.isAfter(now)) {
      await _localNotificationService.cancelDeadlineReminders(taskId);

      _scheduledTaskSignatures.remove(taskId);
      return;
    }

    if (_scheduledTaskSignatures[taskId] == deadlineSignature) {
      return;
    }

    try {
      await _localNotificationService.scheduleDeadlineReminders(
        taskId: taskId,
        taskTitle: taskTitle,
        deadline: deadline,
      );

      _scheduledTaskSignatures[taskId] = deadlineSignature;

      debugPrint('Jadwal lokal berhasil disinkronkan: $taskId');
    } catch (error, stackTrace) {
      _scheduledTaskSignatures.remove(taskId);

      debugPrint('Gagal menyinkronkan jadwal: $taskId');
      debugPrint('$error');
      debugPrint('$stackTrace');
    }
  }

  // =====================================================
  // CANCEL TASK SCHEDULE
  // =====================================================

  Future<void> _cancelTaskSchedule(String taskId) async {
    if (kIsWeb) return;

    try {
      await _localNotificationService.cancelDeadlineReminders(taskId);

      _scheduledTaskSignatures.remove(taskId);

      debugPrint('Jadwal pengingat dibatalkan: $taskId');
    } catch (error) {
      debugPrint('Gagal membatalkan jadwal $taskId: $error');
    }
  }

  // =====================================================
  // MARK OBSOLETE NOTIFICATIONS
  // =====================================================

  Future<void> _markObsoleteNotifications({
    required String userId,
    required Map<String, int> activeDeadlines,
    required Map<String, String> inactiveReasons,
  }) async {
    final snapshot = await _userNotifications(userId)
        .where('source', isEqualTo: 'deadline_reminder')
        .get();

    final batchUpdates =
        <DocumentReference<Map<String, dynamic>>, Map<String, dynamic>>{};

    final tasksToCancel = <String>{};

    for (final document in snapshot.docs) {
      final data = document.data();

      if (data['isDeleted'] == true) {
        continue;
      }

      final taskId = data['taskId']?.toString();

      if (taskId == null || taskId.isEmpty) {
        continue;
      }

      String? obsoleteReason;

      if (inactiveReasons.containsKey(taskId)) {
        obsoleteReason = inactiveReasons[taskId];
      } else if (!activeDeadlines.containsKey(taskId)) {
        obsoleteReason = 'task_not_found';
      } else {
        final oldDeadline = data['deadline'];

        if (oldDeadline is! Timestamp) {
          obsoleteReason = 'invalid_deadline';
        } else {
          final oldDeadlineTime = _effectiveDeadline(oldDeadline)
              .millisecondsSinceEpoch;

          if (oldDeadlineTime != activeDeadlines[taskId]) {
            obsoleteReason = 'deadline_changed';
          }
        }
      }

      if (obsoleteReason == null) {
        continue;
      }

      if (data['isObsolete'] == true) {
        continue;
      }

      batchUpdates[document.reference] = {
        'isObsolete': true,
        'isRead': true,
        'obsoleteAt': FieldValue.serverTimestamp(),
        'obsoleteReason': obsoleteReason,
      };

      if (!activeDeadlines.containsKey(taskId)) {
        tasksToCancel.add(taskId);
      }

      debugPrint(
        'Notifikasi obsolete: ${document.id} '
        '($obsoleteReason)',
      );
    }

    // Firestore membatasi batch maksimal 500 operasi.
    final references = batchUpdates.keys.toList();

    for (var i = 0; i < references.length; i += 400) {
      final batch = _firestore.batch();

      final end = (i + 400 < references.length) ? i + 400 : references.length;

      for (final reference in references.sublist(i, end)) {
        batch.update(reference, batchUpdates[reference]!);
      }

      await batch.commit();
    }

    for (final taskId in tasksToCancel) {
      await _cancelTaskSchedule(taskId);
    }
  }

  // =====================================================
  // CHECK AND CREATE REMINDERS
  // =====================================================

  Future<int> checkAndCreateDueReminders({
    required String userId,
    DateTime? currentTime,
  }) async {
    if (userId.trim().isEmpty) {
      throw ArgumentError('User ID kosong.');
    }

    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      throw StateError('User ID tidak sesuai dengan akun login.');
    }

    if (_isCheckingDeadline) {
      _pendingUserId = userId;
      return 0;
    }

    _isCheckingDeadline = true;

    int createdCount = 0;

    final activeDeadlines = <String, int>{};

    final inactiveReasons = <String, String>{};

    try {
      final now = (currentTime ?? DateTime.now()).toLocal();

      final today = DateTime(now.year, now.month, now.day);

      debugPrint('========== DEADLINE CHECK ==========');
      debugPrint('USER: $userId');
      debugPrint('NOW: $now');

      // -----------------------------------------------
      // CHECK NOTIFICATION PERMISSION
      // -----------------------------------------------

      bool permissionGranted = false;

      if (!kIsWeb) {
        permissionGranted = await _localNotificationService
            .isPermissionGranted();
      }

      // -----------------------------------------------
      // GET USER TASKS
      // -----------------------------------------------

      final taskSnapshot = await _firestore
          .collection('tasks')
          .where('userId', isEqualTo: userId)
          .get();

      debugPrint('Jumlah task: ${taskSnapshot.docs.length}');

      for (final taskDocument in taskSnapshot.docs) {
        final taskData = taskDocument.data();

        final taskId = taskDocument.id;

        // ---------------------------------------------
        // CHECK DELETED TASK
        // ---------------------------------------------

        if (taskData['isDeleted'] == true) {
          inactiveReasons[taskId] = 'task_deleted';

          await _cancelTaskSchedule(taskId);

          continue;
        }

        // ---------------------------------------------
        // CHECK COMPLETED TASK
        // ---------------------------------------------

        if (_isCompleted(taskData)) {
          inactiveReasons[taskId] = 'task_completed';

          await _cancelTaskSchedule(taskId);

          continue;
        }

        // ---------------------------------------------
        // CHECK DEADLINE
        // ---------------------------------------------

        final deadlineValue = taskData['deadline'];

        if (deadlineValue is! Timestamp) {
          inactiveReasons[taskId] = 'invalid_deadline';

          await _cancelTaskSchedule(taskId);

          debugPrint('Deadline tidak valid: $taskId');

          continue;
        }

        final deadline = _effectiveDeadline(deadlineValue);

        final remaining = deadline.difference(now);

        final taskTitle =
            taskData['title']?.toString() ??
            taskData['taskTitle']?.toString() ??
            'Tugas tanpa judul';

        debugPrint('TASK: $taskTitle');
        debugPrint('DEADLINE: $deadline');
        debugPrint('SISA WAKTU: $remaining');

        // Simpan deadline aktif untuk rekonsiliasi.
        activeDeadlines[taskId] = deadline.millisecondsSinceEpoch;

        // ---------------------------------------------
        // SYNC NATIVE SCHEDULE
        // ---------------------------------------------

        await _syncLocalSchedule(
          taskId: taskId,
          taskTitle: taskTitle,
          deadline: deadline,
          permissionGranted: permissionGranted,
          now: now,
        );

        // Deadline sudah lewat.
        if (remaining <= Duration.zero) {
          continue;
        }

        // ---------------------------------------------
        // GET TASK CREATED AT
        // ---------------------------------------------

        final createdAtValue = taskData['createdAt'];

        final DateTime? taskCreatedAt = createdAtValue is Timestamp
            ? createdAtValue.toDate().toLocal()
            : null;

        int? reminderDays;

        DateTime? scheduledAt;

        bool showImmediately = false;

        // ---------------------------------------------
        // H-0: LESS THAN 24 HOURS
        // ---------------------------------------------

        if (remaining <= const Duration(hours: 24)) {
          reminderDays = 0;

          scheduledAt = deadline.subtract(const Duration(hours: 24));

          if (taskCreatedAt != null && taskCreatedAt.isAfter(scheduledAt)) {
            showImmediately = true;
          }
        } else {
          // -------------------------------------------
          // H-3, H-2, H-1
          // -------------------------------------------

          for (final daysBefore in [3, 2, 1]) {
            final reminderDate = DateTime(
              deadline.year,
              deadline.month,
              deadline.day,
            ).subtract(Duration(days: daysBefore));

            final reminderDay = DateTime(
              reminderDate.year,
              reminderDate.month,
              reminderDate.day,
            );

            final candidateSchedule = DateTime(
              reminderDate.year,
              reminderDate.month,
              reminderDate.day,
              9,
            );

            if (candidateSchedule.isAfter(now)) {
              continue;
            }

            var effectiveSchedule = candidateSchedule;

            if (taskCreatedAt != null) {
              final createdDay = DateTime(
                taskCreatedAt.year,
                taskCreatedAt.month,
                taskCreatedAt.day,
              );

              if (createdDay.isAfter(reminderDay)) {
                if (createdDay.year == reminderDay.year &&
                    createdDay.month == reminderDay.month &&
                    createdDay.day == reminderDay.day &&
                    taskCreatedAt.isAfter(candidateSchedule)) {
                  effectiveSchedule = now;
                } else {
                  continue;
                }
              }
            } else if (reminderDay.isBefore(today)) {
              continue;
            }

            if (reminderDays == null || daysBefore < reminderDays) {
              reminderDays = daysBefore;

              scheduledAt = effectiveSchedule;

              showImmediately =
                  taskCreatedAt != null &&
                  taskCreatedAt.isAfter(candidateSchedule);
            }
          }
        }

        if (reminderDays == null || scheduledAt == null) {
          continue;
        }

        final days = reminderDays;

        final schedule = scheduledAt;

        // ---------------------------------------------
        // CREATE NOTIFICATION ID
        // ---------------------------------------------

        final reminderType = 'H-$days';

        final notificationId =
            '${taskId}_${deadline.millisecondsSinceEpoch}_$reminderType';

        final notificationRef = _userNotifications(userId).doc(notificationId);

        final message = days == 0
            ? 'Deadline tugas "$taskTitle" kurang dari 24 jam lagi.'
            : 'Deadline tugas "$taskTitle" tersisa $days hari.';

        // ---------------------------------------------
        // CREATE / REACTIVATE FIRESTORE DOCUMENT
        // ---------------------------------------------

        final wasCreated = await _firestore.runTransaction<bool>((
          transaction,
        ) async {
          final existing = await transaction.get(notificationRef);

          if (existing.exists) {
            final oldData = existing.data() ?? {};

            // Jangan membuat ulang notifikasi
            // yang sebelumnya dihapus pengguna.
            if (oldData['isDeleted'] == true) {
              return false;
            }

            // Aktifkan kembali jika sebelumnya obsolete.
            if (oldData['isObsolete'] == true) {
              transaction.set(notificationRef, {
                'userId': userId,
                'taskId': taskId,
                'taskTitle': taskTitle,
                'title': 'Pengingat Deadline',
                'message': message,
                'reminderType': reminderType,
                'daysBefore': days,
                'deadline': deadlineValue,
                'scheduledAt': Timestamp.fromDate(schedule),
                'createdAt': FieldValue.serverTimestamp(),
                'isRead': false,
                'isObsolete': false,
                'obsoleteAt': null,
                'obsoleteReason': null,
                'isDeleted': false,
                'deletedAt': null,
                'source': 'deadline_reminder',
                'browserNotificationShown': false,
                'browserNotificationShownAt': null,
                'localNotificationShown': false,
              });

              return true;
            }

            return false;
          }

          transaction.set(notificationRef, {
            'userId': userId,
            'taskId': taskId,
            'taskTitle': taskTitle,
            'title': 'Pengingat Deadline',
            'message': message,
            'reminderType': reminderType,
            'daysBefore': days,
            'deadline': deadlineValue,
            'scheduledAt': Timestamp.fromDate(schedule),
            'createdAt': FieldValue.serverTimestamp(),
            'isRead': false,
            'isObsolete': false,
            'obsoleteAt': null,
            'obsoleteReason': null,
            'isDeleted': false,
            'deletedAt': null,
            'source': 'deadline_reminder',
            'browserNotificationShown': false,
            'browserNotificationShownAt': null,
            'localNotificationShown': false,
          });

          return true;
        });

        if (wasCreated) {
          createdCount++;
        }

        // ---------------------------------------------
        // PREVENT DUPLICATE PROCESSING
        // ---------------------------------------------

        if (!_processingNotificationIds.add(notificationId)) {
          continue;
        }

        try {
          final notificationSnapshot = await notificationRef.get();

          if (!notificationSnapshot.exists) {
            continue;
          }

          final notificationData = notificationSnapshot.data();

          if (notificationData == null) {
            continue;
          }

          if (notificationData['isObsolete'] == true ||
              notificationData['isDeleted'] == true ||
              notificationData['isRead'] == true) {
            continue;
          }

          // -------------------------------------------
          // WEB NOTIFICATION
          // -------------------------------------------

          if (kIsWeb) {
            if (notificationData['browserNotificationShown'] == true) {
              continue;
            }

            final wasShown = await _localNotificationService
                .showDeadlineReminder(
                  notificationKey: notificationId,
                  taskTitle: taskTitle,
                  daysBefore: days,
                );

            if (!wasShown) {
              debugPrint('Izin notifikasi browser belum tersedia.');

              continue;
            }

            await notificationRef.update({
              'browserNotificationShown': true,
              'browserNotificationShownAt': FieldValue.serverTimestamp(),
            });

            debugPrint('Notifikasi browser ditampilkan: $notificationId');
          } else {
            // -----------------------------------------
            // ANDROID / IOS NOTIFICATION
            // -----------------------------------------

            if (!permissionGranted) {
              continue;
            }

            if (showImmediately &&
                notificationData['localNotificationShown'] != true) {
              final wasShown = await _localNotificationService
                  .showDeadlineReminder(
                    notificationKey: notificationId,
                    taskTitle: taskTitle,
                    daysBefore: days,
                  );

              if (!wasShown) {
                continue;
              }

              await notificationRef.update({
                'localNotificationShown': true,
                'localNotificationShownAt': FieldValue.serverTimestamp(),
              });

              debugPrint(
                'Notifikasi native langsung ditampilkan: '
                '$notificationId',
              );
            }
          }
        } catch (error, stackTrace) {
          debugPrint('Notification error: $error');
          debugPrint('$stackTrace');
        } finally {
          _processingNotificationIds.remove(notificationId);
        }
      }

      // -----------------------------------------------
      // RECONCILE OLD NOTIFICATIONS
      // -----------------------------------------------

      await _markObsoleteNotifications(
        userId: userId,
        activeDeadlines: activeDeadlines,
        inactiveReasons: inactiveReasons,
      );

      debugPrint('TOTAL NOTIFIKASI BARU: $createdCount');

      debugPrint('TOTAL TASK AKTIF: ${activeDeadlines.length}');

      return createdCount;
    } finally {
      _isCheckingDeadline = false;

      final pendingUserId = _pendingUserId;

      _pendingUserId = null;

      if (pendingUserId != null &&
          FirebaseAuth.instance.currentUser?.uid == pendingUserId) {
        scheduleMicrotask(() {
          unawaited(_runAutomaticCheck(pendingUserId));
        });
      }
    }
  }

  // =====================================================
  // DELETE NOTIFICATION
  // SOFT DELETE
  // =====================================================

  Future<void> deleteNotification({
    required String userId,
    required String notificationId,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null || currentUser.uid != userId) {
      throw StateError(
        'Pengguna tidak memiliki akses untuk menghapus notifikasi.',
      );
    }

    final notificationRef = _userNotifications(userId).doc(notificationId);

    final snapshot = await notificationRef.get();

    if (!snapshot.exists) {
      throw Exception('Notifikasi tidak ditemukan.');
    }

    final data = snapshot.data();

    if (data?['isDeleted'] == true) {
      return;
    }

    await notificationRef.update({
      'isDeleted': true,
      'isRead': true,
      'deletedAt': FieldValue.serverTimestamp(),
    });

    debugPrint('NOTIFIKASI BERHASIL DIHAPUS: $notificationId');
  }

  // =====================================================
  // MARK AS READ
  // =====================================================

  Future<void> markAsRead({
    required String userId,
    required String notificationId,
  }) async {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null || currentUser.uid != userId) {
      throw StateError('Pengguna tidak memiliki akses.');
    }

    final notificationRef = _userNotifications(userId).doc(notificationId);

    final snapshot = await notificationRef.get();

    if (!snapshot.exists) {
      throw Exception('Notifikasi tidak ditemukan.');
    }

    final data = snapshot.data();

    if (data?['isDeleted'] == true) {
      throw StateError('Notifikasi sudah dihapus.');
    }

    await notificationRef.update({'isRead': true});

    debugPrint('NOTIFIKASI DIBACA: $notificationId');
  }

  // =====================================================
  // DISPOSE
  // =====================================================

  Future<void> dispose() async {
    WidgetsBinding.instance.removeObserver(this);

    _periodicTimer?.cancel();
    _periodicTimer = null;

    await _authSubscription?.cancel();
    _authSubscription = null;

    _scheduledTaskSignatures.clear();

    debugPrint('NotificationService disposed.');
  }
}