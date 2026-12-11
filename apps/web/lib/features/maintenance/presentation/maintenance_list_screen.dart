import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_state.dart';
import '../../camera/presentation/photo_preview_dialog.dart';
import '../../motors/application/motor_providers.dart';
import '../../motors/domain/motor.dart';
import '../../notifications/application/notification_providers.dart';
import '../application/maintenance_export_service.dart';
import '../application/maintenance_providers.dart';
import '../domain/maintenance_record.dart';
import 'maintenance_form_dialog.dart';
import 'part_consequence_dialog.dart';

class MaintenanceListScreen extends ConsumerStatefulWidget {
  const MaintenanceListScreen({super.key});

  static const routeName = '/maintenance';

  @override
  ConsumerState<MaintenanceListScreen> createState() =>
      _MaintenanceListScreenState();
}

class _MaintenanceListScreenState extends ConsumerState<MaintenanceListScreen> {
  MaintenanceStatus? _statusFilter;

  int _resolveCurrentKm(MaintenanceRecord record, List<Motor> motors) {
    final matchingMotor = motors.cast<Motor?>().firstWhere(
          (m) => m?.id == record.motorId,
          orElse: () => null,
        );
    return matchingMotor?.currentKilometer ?? record.lastReplacedKilometer;
  }

  @override
  Widget build(BuildContext context) {
    final maintenance = ref.watch(maintenanceListProvider);
    final motors = ref.watch(motorListProvider).valueOrNull ?? const <Motor>[];
    final items = maintenance.valueOrNull ?? const <MaintenanceRecord>[];
    final motorKilometers = {
      for (final m in motors) m.id: m.currentKilometer,
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengingat & Perawatan'),
        actions: [
          if (items.isNotEmpty)
            IconButton(
              key: const Key('exportMaintenanceCsvButton'),
              icon: const Icon(Icons.file_download_outlined),
              tooltip: 'Ekspor Laporan Servis (CSV)',
              onPressed: () =>
                  _showExportDialog(context, items, motorKilometers),
            ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: 'Pusat Notifikasi Servis',
            onPressed: () => Navigator.pushNamed(context, '/notifications'),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('addMaintenanceButton'),
        onPressed: () => _showForm(context),
        icon: const Icon(Icons.add_task),
        label: const Text('Catat servis part'),
        tooltip: 'Catat servis atau penggantian komponen baru',
      ),
      body: maintenance.when(
        skipLoadingOnRefresh: false,
        loading: () => const Center(
          child: CircularProgressIndicator(key: Key('initialLoading')),
        ),
        error: (error, _) => ErrorState(
          message: error.toString(),
          onRetry: () => ref.read(maintenanceListProvider.notifier).reload(),
        ),
        data: (items) {
          // Synchronize maintenance alerts into notifications automatically
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref
                .read(notificationListProvider.notifier)
                .syncFromMaintenance(items, motors);
          });

          if (items.isEmpty) {
            return EmptyState(
              title: 'Belum ada catatan servis part',
              message:
                  'Catat kapan terakhir Anda servis, ganti oli, ban, atau kampas rem '
                  'untuk mengaktifkan pengingat dan edukasi akibatnya jika telat ganti.',
              actionLabel: 'Catat servis pertama',
              icon: Icons.build_circle_outlined,
              onAction: () => _showForm(context),
            );
          }

          final summary = MaintenanceExportService.generateSummary(
            items,
            motorKilometers: motorKilometers,
          );
          final filteredItems = _statusFilter == null
              ? items
              : items.where((record) {
                  final currentKm = _resolveCurrentKm(record, motors);
                  return record.calculateStatus(currentKm) == _statusFilter;
                }).toList();

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(
                children: [
                  _MaintenanceSummaryBanner(summary: summary),
                  _MaintenanceFilterBar(
                    selectedStatus: _statusFilter,
                    summary: summary,
                    onSelected: (status) =>
                        setState(() => _statusFilter = status),
                  ),
                  Expanded(
                    child: filteredItems.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.filter_alt_off_outlined,
                                    size: 44,
                                    color: Colors.grey.shade400,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Tidak ada komponen berstatus "${_statusFilter!.label}".',
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton(
                                    onPressed: () =>
                                        setState(() => _statusFilter = null),
                                    child: const Text('Tampilkan Semua'),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () async {
                              await ref
                                  .read(maintenanceListProvider.notifier)
                                  .reload();
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Catatan perawatan berhasil diperbarui',
                                    ),
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              }
                            },
                            child: ListView.separated(
                              key: const Key('maintenanceList'),
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                              itemCount: filteredItems.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final record = filteredItems[index];
                                final matchingMotor =
                                    motors.cast<Motor?>().firstWhere(
                                          (m) => m?.id == record.motorId,
                                          orElse: () => null,
                                        );
                                final currentKm =
                                    matchingMotor?.currentKilometer ??
                                        record.lastReplacedKilometer;

                                return _MaintenanceCard(
                                  record: record,
                                  motor: matchingMotor,
                                  currentKm: currentKm,
                                  onEdit: () =>
                                      _showForm(context, record: record),
                                  onDelete: () =>
                                      _confirmDelete(context, ref, record),
                                  onLearnConsequences: () =>
                                      _showConsequences(
                                          context, record.partType),
                                  onPreviewPhoto: record.photoUrl.isNotEmpty
                                      ? () => _previewPhoto(context, record)
                                      : null,
                                );
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showExportDialog(
    BuildContext context,
    List<MaintenanceRecord> items,
    Map<String, int> motorKilometers,
  ) async {
    final csv = MaintenanceExportService.exportToCsv(
      items,
      motorKilometers: motorKilometers,
    );
    final summary = MaintenanceExportService.generateSummary(
      items,
      motorKilometers: motorKilometers,
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Ekspor Laporan Perawatan (CSV)'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520, maxHeight: 380),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Total ${summary.totalRecords} catatan • '
                  '${summary.urgentCount} ganti segera, '
                  '${summary.warningCount} perhatian, '
                  '${summary.safeCount} aman.',
                  style: Theme.of(dialogContext).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: SelectableText(
                    csv,
                    key: const Key('exportedCsvPreview'),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            key: const Key('copyMaintenanceCsvButton'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (!dialogContext.mounted) return;
              Navigator.pop(dialogContext);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Laporan CSV berhasil disalin ke clipboard!'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
            icon: const Icon(Icons.copy_outlined, size: 18),
            label: const Text('Salin CSV'),
          ),
        ],
      ),
    );
  }

  Future<void> _showForm(BuildContext context, {MaintenanceRecord? record}) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => MaintenanceFormDialog(record: record),
    );

    if (result == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_outline, color: Colors.white, size: 20),
              const SizedBox(width: 10),
              Text(
                record == null
                    ? 'Catatan servis baru berhasil disimpan!'
                    : 'Catatan servis ${record.partType} berhasil diperbarui!',
              ),
            ],
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showConsequences(BuildContext context, String partName) async {
    await showDialog<void>(
      context: context,
      builder: (_) => PartConsequenceDialog(partName: partName),
    );
  }

  Future<void> _previewPhoto(BuildContext context, MaintenanceRecord record) async {
    await showDialog<void>(
      context: context,
      builder: (_) => PhotoPreviewDialog(
        photoUrl: record.photoUrl,
        title: 'Bukti Nota Servis: ${record.partType}',
        date: record.lastReplacedAt,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    MaintenanceRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Catatan?'),
        content: Text(
          'Catatan penggantian ${record.partType} akan dihapus dari aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Text('Menghapus catatan ${record.partType}...'),
            ],
          ),
          duration: const Duration(milliseconds: 700),
        ),
      );

      final success = await ref.read(maintenanceListProvider.notifier).delete(record.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.delete_outline, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Text('Catatan servis ${record.partType} berhasil dihapus.'),
              ],
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal menghapus catatan ${record.partType}. Silakan coba lagi.'),
            backgroundColor: Colors.red.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _MaintenanceCard extends StatelessWidget {
  const _MaintenanceCard({
    required this.record,
    required this.motor,
    required this.currentKm,
    required this.onEdit,
    required this.onDelete,
    required this.onLearnConsequences,
    this.onPreviewPhoto,
  });

  final MaintenanceRecord record;
  final Motor? motor;
  final int currentKm;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onLearnConsequences;
  final VoidCallback? onPreviewPhoto;

  @override
  Widget build(BuildContext context) {
    final status = record.calculateStatus(currentKm);
    final remainingKm = record.calculateRemainingKm(currentKm);
    final remainingDays = record.calculateRemainingDays();
    final theme = Theme.of(context);

    final Color statusColor;
    final IconData statusIcon;
    switch (status) {
      case MaintenanceStatus.urgent:
        statusColor = Colors.red.shade700;
        statusIcon = Icons.error_outline;
      case MaintenanceStatus.warning:
        statusColor = Colors.orange.shade800;
        statusIcon = Icons.warning_amber_rounded;
      case MaintenanceStatus.safe:
        statusColor = Colors.green.shade700;
        statusIcon = Icons.check_circle_outline;
    }

    final dateStr = record.lastReplacedAt.toIso8601String().split('T').first;
    final motorLabel = motor != null ? '${motor!.brand} ${motor!.model}' : 'Motor Utama';

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: statusColor.withValues(alpha: 0.12),
                  child: Icon(statusIcon, color: statusColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              record.partType,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (record.photoUrl.isNotEmpty) ...[
                            InkWell(
                              onTap: onPreviewPhoto,
                              borderRadius: BorderRadius.circular(4),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.receipt_long,
                                      size: 16,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'Nota',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                          ],
                        ],
                      ),
                      Text(
                        '$motorLabel • Ganti terakhir: $dateStr (${record.lastReplacedKilometer} km)',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Semantics(
                  label: 'Status servis: ${status.label}',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: statusColor),
                    ),
                    child: Text(
                      status.label,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Opsi untuk servis ${record.partType}',
                  onSelected: (val) => val == 'edit' ? onEdit() : onDelete(),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('Sisa Jarak Tempuh', style: TextStyle(fontSize: 12)),
                      Text(
                        remainingKm > 0 ? '$remainingKm km' : 'Lewat ${remainingKm.abs()} km!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: remainingKm <= 0 ? Colors.red : null,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      const Text('Estimasi Waktu', style: TextStyle(fontSize: 12)),
                      Text(
                        remainingDays > 0 ? '$remainingDays hari' : 'Lewat ${remainingDays.abs()} hari!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: remainingDays <= 0 ? Colors.red : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onLearnConsequences,
                    icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                    label: Text(
                      'Kalo ${record.partType} gak diganti bakal apa?',
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: statusColor,
                      side: BorderSide(color: statusColor),
                    ),
                  ),
                ),
                if (record.photoUrl.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.image_outlined),
                    tooltip: 'Lihat Foto Nota Servis',
                    onPressed: onPreviewPhoto,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MaintenanceSummaryBanner extends StatelessWidget {
  const _MaintenanceSummaryBanner({required this.summary});

  final MaintenanceSummaryReport summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasUrgent = summary.hasUrgentParts;
    final bgColor = hasUrgent
        ? Colors.red.shade50
        : (summary.isAllSafe ? Colors.green.shade50 : Colors.orange.shade50);
    final borderColor = hasUrgent
        ? Colors.red.shade200
        : (summary.isAllSafe ? Colors.green.shade200 : Colors.orange.shade200);
    final accentColor = hasUrgent
        ? Colors.red.shade800
        : (summary.isAllSafe ? Colors.green.shade800 : Colors.orange.shade900);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Container(
        key: const Key('maintenanceSummaryBanner'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(
              hasUrgent
                  ? Icons.warning_amber_rounded
                  : (summary.isAllSafe
                      ? Icons.verified_outlined
                      : Icons.info_outline),
              color: accentColor,
              size: 20,
            ),
            Text(
              summary.isAllSafe
                  ? 'Semua ${summary.totalRecords} komponen dalam kondisi aman.'
                  : 'Risiko tertunda: ${summary.urgentCount} segera ganti, '
                      '${summary.warningCount} perhatian '
                      '(Estimasi risiko Rp${summary.totalEstimatedRiskCost})',
              style: theme.textTheme.bodySmall?.copyWith(
                color: accentColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaintenanceFilterBar extends StatelessWidget {
  const _MaintenanceFilterBar({
    required this.selectedStatus,
    required this.summary,
    required this.onSelected,
  });

  final MaintenanceStatus? selectedStatus;
  final MaintenanceSummaryReport summary;
  final ValueChanged<MaintenanceStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = <(MaintenanceStatus?, String, int)>[
      (null, 'Semua', summary.totalRecords),
      (MaintenanceStatus.urgent, MaintenanceStatus.urgent.label, summary.urgentCount),
      (MaintenanceStatus.warning, MaintenanceStatus.warning.label, summary.warningCount),
      (MaintenanceStatus.safe, MaintenanceStatus.safe.label, summary.safeCount),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: options.map((entry) {
          final status = entry.$1;
          final label = entry.$2;
          final count = entry.$3;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              key: Key('maintenanceFilter_${status?.name ?? 'all'}'),
              label: Text('$label ($count)'),
              selected: selectedStatus == status,
              onSelected: (_) => onSelected(status),
            ),
          );
        }).toList(),
      ),
    );
  }
}
