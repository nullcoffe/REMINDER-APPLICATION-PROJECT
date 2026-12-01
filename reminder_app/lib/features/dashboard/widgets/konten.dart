
import 'package:flutter/material.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../models/task_model.dart';
import '../../../services/task_service.dart';

import 'sambutan.dart';
import 'pencarian.dart';
import 'card_item_tugas.dart';
import 'kosong.dart';
import 'summary_card.dart';
import 'filter_bar.dart';
import 'skeleton_card.dart';

/// Konten utama dashboard yang menampilkan ringkasan dan daftar tugas.
class DashboardContent extends StatelessWidget {
  final String? userId;
  final TaskService taskService;
  final String selectedFilter;
  final TextEditingController searchController;
  final int currentNavIndex;
  final ValueChanged<int> onNavTap;
  final ValueChanged<String> onFilterChanged;

  const DashboardContent({
    super.key,
    required this.userId,
    required this.taskService,
    required this.selectedFilter,
    required this.searchController,
    required this.currentNavIndex,
    required this.onNavTap,
    required this.onFilterChanged,
  });

  /// Menyeragamkan format status dari Firestore.
  String _normalizeStatus(dynamic status) {
    return status
        .toString()
        .split('.')
        .last
        .replaceAll('_', ' ')
        .trim()
        .toLowerCase();
  }

  /// Menyaring daftar tugas berdasarkan kategori status.
  List<TaskModel> _applyFilter(
    List<TaskModel> tasks,
    String filter,
  ) {
    switch (filter) {
      case 'To Do':
        return tasks.where((task) {
          final status = _normalizeStatus(task.status);

          return status == 'to do' ||
              status == 'todo' ||
              status == 'pending';
        }).toList();

      case 'In Progress':
        return tasks.where((task) {
          return _normalizeStatus(task.status) ==
              'in progress';
        }).toList();

      default:
        return tasks;
    }
  }

  /// Menyaring tugas berdasarkan kata kunci pencarian.
  ///
  /// Pencarian meliputi:
  /// 1. Judul tugas.
  /// 2. Deskripsi tugas.
  /// 3. Kategori tugas.
  ///
  /// Tidak membedakan huruf besar dan kecil.
  List<TaskModel> _applySearch(
    List<TaskModel> tasks,
    String query,
  ) {
    if (query.trim().isEmpty) {
      return tasks;
    }

    final keywords = query
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();

    return tasks.where((task) {
      final searchableText = [
        task.title,
        task.description,
        task.categoryId,
      ]
          .join(' ')
          .toLowerCase()
          .replaceAll('_', ' ')
          .replaceAll('-', ' ');

      // Semua kata kunci harus ditemukan.
      return keywords.every(
        (keyword) => searchableText.contains(keyword),
      );
    }).toList();
  }

  /// Navigasi ke halaman detail tugas.
  void _goToDetail(
    BuildContext context,
    TaskModel task,
  ) {
    Navigator.pushNamed(
      context,
      AppRoutes.taskDetail,
      arguments: task,
    );
  }

  /// Tampilan ketika pencarian tidak menemukan tugas.
  Widget _buildNoSearchResult(
    String query,
    ColorScheme colorScheme,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 36,
        horizontal: 20,
      ),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: colorScheme.onSurfaceVariant,
          ),

          const SizedBox(height: 12),

          Text(
            'Tugas tidak ditemukan',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: colorScheme.onSurface,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Tidak ada tugas yang cocok dengan "$query". '
            'Coba kata kunci lainnya.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme =
        Theme.of(context).colorScheme;

    if (userId == null) {
      return Center(
        child: Text(
          'Silakan login terlebih dahulu',
          style: TextStyle(
            color: colorScheme.onSurface,
          ),
        ),
      );
    }

    return StreamBuilder<List<TaskModel>>(
      stream: taskService.getTasks(userId!),

      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return Column(
            children: const [
              SkeletonCard(),
              SkeletonCard(),
              SkeletonCard(),
            ],
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error: ${snapshot.error}',
              style: TextStyle(
                color: colorScheme.onSurface,
              ),
            ),
          );
        }

        // Semua tugas dari Firestore.
        final List<TaskModel> allTasks =
            snapshot.data ?? [];

        // Tugas yang belum selesai.
        final activeTasks = allTasks.where((task) {
          final status =
              _normalizeStatus(task.status);

          return status != 'done' &&
              status != 'completed';
        }).toList();

        // Tugas yang sudah selesai.
        final completedTasks = allTasks.where((task) {
          final status =
              _normalizeStatus(task.status);

          return status == 'done' ||
              status == 'completed';
        }).toList();

        // Tugas dengan deadline maksimal tiga hari.
        final deadlineTasks = activeTasks.where((task) {
          try {
            final deadline = task.deadline.toDate();

            return deadline
                    .difference(DateTime.now())
                    .inDays <=
                3;
          } catch (e) {
            return false;
          }
        }).toList();

        return SingleChildScrollView(
          padding: const EdgeInsets.all(
            AppSizes.pagePadding,
          ),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              // =========================================
              // SAMBUTAN
              // =========================================

              const GreetingCard(),

              const SizedBox(
                height: AppSizes.spaceL,
              ),

              // =========================================
              // RINGKASAN TUGAS
              // =========================================

              Row(
                children: [
                  Expanded(
                    child: SummaryCard(
                      title: 'Tugas Aktif',
                      value: activeTasks.length.toString(),
                      icon: Icons.assignment_outlined,
                      color: colorScheme.primary,
                    ),
                  ),

                  const SizedBox(
                    width: AppSizes.spaceS,
                  ),

                  Expanded(
                    child: SummaryCard(
                      title: 'Selesai',
                      value:
                          completedTasks.length.toString(),
                      icon: Icons.check_circle_outline,
                      color: Colors.green,
                    ),
                  ),

                  const SizedBox(
                    width: AppSizes.spaceS,
                  ),

                  Expanded(
                    child: SummaryCard(
                      title: 'Deadline',
                      value:
                          deadlineTasks.length.toString(),
                      icon: Icons.timer_outlined,
                      color: colorScheme.error,
                    ),
                  ),
                ],
              ),

              const SizedBox(
                height: AppSizes.spaceL,
              ),

              // =========================================
              // KOLOM PENCARIAN
              // =========================================

              SearchBarWidget(
                controller: searchController,
              ),

              const SizedBox(
                height: AppSizes.spaceL,
              ),

              // =========================================
              // FILTER STATUS
              // =========================================

              FilterBar(
                selectedFilter: selectedFilter,
                onFilterChanged: onFilterChanged,
              ),

              const SizedBox(
                height: AppSizes.spaceL,
              ),

              // =========================================
              // HASIL PENCARIAN REAL-TIME
              // =========================================

              ValueListenableBuilder<TextEditingValue>(
                valueListenable: searchController,

                builder: (
                  context,
                  searchValue,
                  child,
                ) {
                  final query =
                      searchValue.text.trim();

                  // Filter status terlebih dahulu.
                  final statusFilteredTasks =
                      _applyFilter(
                    activeTasks,
                    selectedFilter,
                  );

                  // Kemudian filter berdasarkan pencarian.
                  final filteredTasks =
                      _applySearch(
                    statusFilteredTasks,
                    query,
                  );

                  return Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,

                    children: [
                      // =================================
                      // JUDUL DAN JUMLAH HASIL
                      // =================================

                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,

                        children: [
                          Expanded(
                            child: Text(
                              query.isEmpty
                                  ? 'Daftar Tugas Aktif'
                                  : 'Hasil Pencarian',

                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize:
                                    AppSizes.fontSizeLarge,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),

                          Container(
                            padding:
                                AppSizes.badgePadding,

                            decoration: BoxDecoration(
                              color:
                                  colorScheme.primaryContainer,

                              borderRadius:
                                  BorderRadius.circular(
                                AppSizes.radiusDefault,
                              ),
                            ),

                            child: Text(
                              '${filteredTasks.length} tugas',

                              style: TextStyle(
                                color: colorScheme
                                    .onPrimaryContainer,
                                fontSize:
                                    AppSizes.fontSizeSmall,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(
                        height: AppSizes.spaceM,
                      ),

                      // =================================
                      // DAFTAR HASIL PENCARIAN
                      // =================================

                      if (filteredTasks.isEmpty)
                        query.isNotEmpty
                            ? _buildNoSearchResult(
                                query,
                                colorScheme,
                              )
                            : const EmptyStateWidget()

                      else
                        ...filteredTasks.map(
                          (task) => Padding(
                            padding:
                                const EdgeInsets.only(
                              bottom: AppSizes.spaceM,
                            ),

                            child: TaskCardItem(
                              task: task,

                              onTap: () {
                                _goToDetail(
                                  context,
                                  task,
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
