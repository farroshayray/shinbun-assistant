import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../widgets/common.dart';
import 'plan_page.dart';

/// Kartu progres pengantaran yang belum selesai: lanjutkan atau hapus.
class UnfinishedCard extends StatelessWidget {
  const UnfinishedCard({
    super.key,
    required this.record,
    this.showAreas = true,
  });
  final DeliveryRecord record;

  /// Tampilkan nama wilayah (tidak perlu di halaman wilayah itu sendiri,
  /// kecuali rute gabungan).
  final bool showAreas;

  Future<void> _delete(BuildContext context) async {
    final l = L10n.of(context);
    if (!await confirm(context, l.unfinishedDeleteConfirm)) return;
    await AppDb.instance.deleteDelivery(record.id!);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final r = record;
    final total = r.total;
    final names = showAreas || r.areaNames.length > 1;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: cs.tertiaryContainer.withValues(alpha: 0.55),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => resumeDelivery(context, r),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: cs.tertiary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      l.unfinished,
                      style: TextStyle(
                        color: cs.onTertiary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.schedule, size: 14, color: cs.onSurfaceVariant),
                  const SizedBox(width: 3),
                  Expanded(
                    child: Text(
                      whenText(context, r.finishedAt),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l.delete,
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _delete(context),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              if (names)
                Padding(
                  padding: const EdgeInsets.only(right: 10, bottom: 6),
                  child: Text(
                    r.areaNames.join(' + '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 8,
                          value: total == 0 ? 0 : r.done / total,
                          color: cs.tertiary,
                          backgroundColor: cs.surface,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${r.done}/$total',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: cs.tertiary,
                        foregroundColor: cs.onTertiary,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => resumeDelivery(context, r),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l.resume),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu riwayat: pilih otomatis kartu belum selesai atau selesai.
class DeliveryCard extends StatelessWidget {
  const DeliveryCard({
    super.key,
    required this.record,
    this.showAreas = true,
    this.showDate = false,
  });
  final DeliveryRecord record;
  final bool showAreas;

  /// Tampilkan tanggal di kartu (bila tidak ada judul tanggal di atasnya).
  final bool showDate;

  @override
  Widget build(BuildContext context) => record.unfinished
      ? UnfinishedCard(record: record, showAreas: showAreas)
      : DoneDeliveryCard(
          record: record,
          showAreas: showAreas,
          showDate: showDate,
        );
}

/// Kartu pengantaran yang sudah selesai: antar lagi atau hapus.
class DoneDeliveryCard extends StatelessWidget {
  const DoneDeliveryCard({
    super.key,
    required this.record,
    this.showAreas = true,
    this.showDate = false,
  });
  final DeliveryRecord record;
  final bool showAreas;
  final bool showDate;

  Future<void> _again(BuildContext context) async {
    final l = L10n.of(context);
    final existing = {for (final a in await AppDb.instance.areas()) a.id!};
    final ids = record.areaIds.where(existing.contains).toList();
    if (!context.mounted) return;
    if (ids.length < record.areaIds.length) toast(context, l.areaGone);
    if (ids.isEmpty) return;
    await launchDelivery(context, ids);
  }

  Future<void> _delete(BuildContext context) async {
    if (!await confirm(context, L10n.of(context).historyDeleteConfirm)) return;
    await AppDb.instance.deleteDelivery(record.id!);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final r = record;
    final ml = MaterialLocalizations.of(context);
    final time = showDate
        ? whenText(context, r.startedAt)
        : ml.formatTimeOfDay(TimeOfDay.fromDateTime(r.startedAt));
    final names = showAreas || r.areaNames.length > 1;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          l.completed,
                          style: TextStyle(
                            color: cs.onPrimaryContainer,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: _Info(
                          Icons.schedule,
                          '$time · ${l.minutes(r.duration.inMinutes)}',
                        ),
                      ),
                    ],
                  ),
                  if (names) ...[
                    const SizedBox(height: 4),
                    Text(
                      r.areaNames.join(' + '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      _Info(
                        Icons.check_circle_outline,
                        l.deliveredCount(r.done),
                        color: cs.primary,
                      ),
                      if (r.skipped > 0)
                        _Info(
                          Icons.skip_next_outlined,
                          l.skippedCount(r.skipped),
                          color: cs.error,
                        ),
                      if (r.distanceM > 0)
                        _Info(
                          Icons.directions_walk,
                          l.walked(formatDistance(r.distanceM)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton.filledTonal(
              tooltip: l.deliverAgain,
              onPressed: () => _again(context),
              icon: const Icon(Icons.replay),
            ),
            PopupMenuButton<String>(
              onSelected: (_) => _delete(context),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'delete', child: Text(l.delete)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.icon, this.text, {this.color});
  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            text,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: c),
          ),
        ),
      ],
    );
  }
}
