
import 'package:flutter/material.dart';

import '../../../core/constants/app_sizes.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/priority_calculator.dart';
import '../../../core/widgets/neu_card.dart';
import '../../../models/task_model.dart';
import '../../../models/checklist_model.dart';
import '../../../services/task_service.dart';
import '../../../services/checklist_service.dart';

// Kartu tugas pada dashboard.
class TaskCardItem extends StatefulWidget {
  final TaskModel task;
  final VoidCallback? onTap;

  const TaskCardItem({
    super.key,
    required this.task,
    this.onTap,
  });

  @override
  State<TaskCardItem> createState() => _TaskCardItemState();
}

class _TaskCardItemState extends State<TaskCardItem> {
  final ChecklistService _checklistService = ChecklistService();

  late Stream<List<ChecklistModel>> _checklistStream;

  // Inisialisasi stream checklist.
  @override
  void initState() {
    super.initState();
    _initializeChecklistStream();
  }

  void _initializeChecklistStream() {
    _checklistStream =
        _checklistService.getChecklist(widget.task.id);
  }

  // Memperbarui stream jika ID tugas berubah.
  @override
  void didUpdateWidget(covariant TaskCardItem oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.task.id != widget.task.id) {
      _initializeChecklistStream();
    }
  }

  // Properti turunan.
  DateTime get _deadline => widget.task.deadline.toDate();

  // Menyeragamkan format status dari Firestore.
  String get _status {
    return widget.task.status
        .replaceAll('_', ' ')
        .replaceAll('-', ' ')
        .trim()
        .toLowerCase();
  }

  // Memeriksa apakah tugas sudah selesai.
  bool get _isCompleted =>
      _status == 'done' || _status == 'completed';

  // Menghitung skor prioritas berdasarkan deadline.
  int get _score =>
      PriorityCalculator.calculateScore(_deadline);

  // Memeriksa apakah prioritas bersifat mendesak.
  bool get _isUrgent => _score >= 80;

  // Memformat tanggal deadline.
  String get _deadlineText {
    final day = _deadline.day.toString().padLeft(2, '0');
    final month = _deadline.month.toString().padLeft(2, '0');

    return '$day/$month/${_deadline.year}';
  }

  // Mengembalikan warna prioritas.
  Color _getPriorityColor(
    int score,
    ColorScheme colorScheme,
  ) {
    if (score >= 80) return colorScheme.error;
    if (score >= 60) return colorScheme.primary;
    if (score >= 40) return colorScheme.secondary;

    return colorScheme.tertiary;
  }

  // Mengembalikan label prioritas.
  String _getPriorityLabel(int score) {
    if (score >= 80) return 'Urgent';
    if (score >= 60) return 'Tinggi';
    if (score >= 40) return 'Sedang';

    return 'Rendah';
  }

  // Mengubah status tugas di Firestore.
  Future<void> _toggleCompletion(
    BuildContext context,
    bool? value,
  ) async {
    if (value == null || value == _isCompleted) return;

    try {
      await TaskService().updateTaskStatus(
        widget.task.id,
        value
            ? AppStrings.statusDone
            : AppStrings.statusTodo,
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengubah status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Membuat badge dengan ikon opsional.
  Widget _badge({
    required String label,
    required Color color,
    required ColorScheme colorScheme,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(
              icon,
              size: 12,
              color: color,
            ),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  // Antarmuka pengguna.
  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final priorityColor = _getPriorityColor(
      _score,
      colorScheme,
    );

    return StreamBuilder<List<ChecklistModel>>(
      stream: _checklistStream,
      builder: (context, snapshot) {
        // Mengambil data checklist.
        final checklist = snapshot.data ?? <ChecklistModel>[];

        // Menghitung jumlah sub-tugas selesai.
        final completedCount = checklist
            .where((item) => item.isCompleted)
            .length;

        // Menghitung total sub-tugas.
        final totalCount = checklist.length;

        // Menghitung persentase progres.
        final double progress = totalCount == 0
            ? (_isCompleted ? 1.0 : 0.0)
            : completedCount / totalCount;

        return InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(
            AppSizes.radiusCard,
          ),
          splashColor: colorScheme.primary.withValues(
            alpha: 0.1,
          ),
          child: NeuCard(
            padding: const EdgeInsets.all(
              AppSizes.spaceM,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Kategori dan deadline.
                Row(
                  children: [
                    _badge(
                      label: widget.task.categoryId.isNotEmpty
                          ? widget.task.categoryId
                          : 'Umum',
                      color: colorScheme.primary,
                      colorScheme: colorScheme,
                    ),
                    const Spacer(),
                    _badge(
                      label: _deadlineText,
                      color: _isUrgent
                          ? colorScheme.error
                          : colorScheme.secondary,
                      colorScheme: colorScheme,
                      icon: Icons.access_time,
                    ),
                  ],
                ),

                const SizedBox(height: AppSizes.spaceM),

                // Checkbox, judul, dan deskripsi.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Checkbox(
                      value: _isCompleted,
                      activeColor: colorScheme.primary,
                      checkColor: colorScheme.onPrimary,
                      side: BorderSide(
                        color: colorScheme.outline,
                      ),
                      onChanged: (value) {
                        _toggleCompletion(context, value);
                      },
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.task.title,
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: AppSizes.fontSizeMedium,
                              fontWeight: FontWeight.bold,
                              decoration: _isCompleted
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.task.description.isNotEmpty
                                ? widget.task.description
                                : 'Tidak ada deskripsi',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: AppSizes.fontSizeSmall,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: AppSizes.spaceM),

                // Progres pengerjaan berdasarkan checklist.
                Container(
                  padding: const EdgeInsets.all(
                    AppSizes.spaceM,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Progres Pengerjaan',
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${(progress * 100).round()}%',
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          backgroundColor: colorScheme.surface,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(
                            colorScheme.primary,
                          ),
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSizes.spaceM),

                // Prioritas, kesulitan, dan jumlah sub-tugas.
                Row(
                  children: [
                    _badge(
                      label: _getPriorityLabel(_score),
                      color: priorityColor,
                      colorScheme: colorScheme,
                      icon: Icons.flag_outlined,
                    ),

                    const SizedBox(width: 8),

                    if (widget.task.difficultyLevel.isNotEmpty)
                      _badge(
                        label: widget.task.difficultyLevel,
                        color: colorScheme.tertiary,
                        colorScheme: colorScheme,
                        icon: Icons.speed_outlined,
                      ),

                    const Spacer(),

                    Icon(
                      Icons.checklist,
                      size: 16,
                      color: colorScheme.onSurfaceVariant,
                    ),

                    const SizedBox(width: 4),

                    Text(
                      snapshot.hasError
                          ? 'Gagal memuat'
                          : '$completedCount/$totalCount Subtask',
                      style: TextStyle(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
