
import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants/app_strings.dart';
import '../models/checklist_model.dart';
import 'task_service.dart';

class ChecklistService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final TaskService _taskService = TaskService();

  // =====================================================
  // SINKRONISASI STATUS TASK BERDASARKAN CHECKLIST
  // =====================================================

  Future<void> _syncTaskStatus(String taskId) async {
    // Ambil seluruh checklist milik tugas.
    final snapshot = await _firestore
        .collection('checklist')
        .where('taskId', isEqualTo: taskId)
        .get();

    final checklist = snapshot.docs;

    // Jika tidak ada checklist, pertahankan status sebelumnya.
    if (checklist.isEmpty) {
      return;
    }

    // Hitung jumlah checklist yang selesai.
    final completedCount = checklist.where((doc) {
      final data = doc.data();
      return data['isCompleted'] == true;
    }).length;

    final totalCount = checklist.length;

    // Tentukan status berdasarkan progres checklist.
    late final String newStatus;

    if (completedCount == 0) {
      newStatus = AppStrings.statusTodo;
    } else if (completedCount == totalCount) {
      newStatus = AppStrings.statusDone;
    } else {
      newStatus = AppStrings.statusInProgress;
    }

    // Validasi kepemilikan tugas dan perbarui status.
    final currentTask =
        await _taskService.getTaskById(taskId);

    // Hindari update Firestore jika status tidak berubah.
    final currentStatus = currentTask.status
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim()
        .toLowerCase();

    if (currentStatus == newStatus.toLowerCase()) {
      return;
    }

    await _taskService.updateTaskStatus(
      taskId,
      newStatus,
    );
  }

  // =====================================================
  // TAMBAH CHECKLIST
  // =====================================================

  Future<void> createChecklist(
    ChecklistModel checklist,
  ) async {
    // Pastikan tugas dimiliki pengguna yang login.
    await _taskService.getTaskById(checklist.taskId);

    await _firestore
        .collection('checklist')
        .doc(checklist.id)
        .set(checklist.toMap());

    // Sinkronisasi status setelah checklist ditambahkan.
    await _syncTaskStatus(checklist.taskId);
  }

  // =====================================================
  // AMBIL CHECKLIST BERDASARKAN TASK
  // =====================================================

  Stream<List<ChecklistModel>> getChecklist(
    String taskId,
  ) {
    return _firestore
        .collection('checklist')
        .where('taskId', isEqualTo: taskId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map(
            (doc) => ChecklistModel.fromMap(
              doc.data(),
              doc.id,
            ),
          )
          .toList();
    });
  }

  // =====================================================
  // UPDATE CHECKLIST
  // =====================================================

  Future<void> updateChecklist(
    ChecklistModel checklist,
  ) async {
    // Validasi kepemilikan tugas.
    await _taskService.getTaskById(checklist.taskId);

    await _firestore
        .collection('checklist')
        .doc(checklist.id)
        .update(checklist.toMap());

    // Sinkronisasi setelah checklist dicentang
    // atau dibatalkan.
    await _syncTaskStatus(checklist.taskId);
  }

  // =====================================================
  // HAPUS CHECKLIST
  // =====================================================

  Future<void> deleteChecklist(
    String checklistId,
  ) async {
    final checklistRef = _firestore
        .collection('checklist')
        .doc(checklistId);

    // Ambil data sebelum dokumen dihapus.
    final checklistSnapshot = await checklistRef.get();

    if (!checklistSnapshot.exists) {
      return;
    }

    final data = checklistSnapshot.data();

    if (data == null) {
      return;
    }

    final taskId = data['taskId'] as String? ?? '';

    if (taskId.isEmpty) {
      throw Exception(
        'ID tugas pada checklist tidak ditemukan.',
      );
    }

    // Pastikan checklist terhubung dengan tugas
    // milik pengguna yang sedang login.
    await _taskService.getTaskById(taskId);

    await checklistRef.delete();

    // Hitung ulang status berdasarkan checklist tersisa.
    await _syncTaskStatus(taskId);
  }
}