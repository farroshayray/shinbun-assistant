import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../services/geo.dart';
import '../widgets/common.dart';
import 'plan_page.dart';

/// Tab Riwayat: catatan pengantaran yang sudah selesai.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final db = AppDb.instance;
  List<DeliveryRecord> _records = [];
  Set<int> _areaIds = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    db.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    db.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final r = await db.deliveries();
    final ids = (await db.areas()).map((a) => a.id!).toSet();
    if (!mounted) return;
    setState(() {
      _records = r;
      _areaIds = ids;
      _loading = false;
    });
  }

  Future<void> _again(DeliveryRecord r) async {
    final ids = r.areaIds.where(_areaIds.contains).toList();
    if (ids.length < r.areaIds.length) {
      toast(context, L10n.of(context).areaGone);
    }
    if (ids.isEmpty) return;
    await launchDelivery(context, ids);
  }

  Future<void> _delete(DeliveryRecord r) async {
    if (!await confirm(context, L10n.of(context).historyDeleteConfirm)) return;
    await db.deleteDelivery(r.id!);
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.tabHistory)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
          ? EmptyState(
              icon: Icons.history,
              title: l.historyEmptyTitle,
              body: l.historyEmptyBody,
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: _records.length,
              itemBuilder: (_, i) {
                final r = _records[i];
                final newDay =
                    i == 0 ||
                    !DateUtils.isSameDay(
                      _records[i - 1].startedAt,
                      r.startedAt,
                    );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (newDay)
                      SectionHeader(
                        MaterialLocalizations.of(
                          context,
                        ).formatFullDate(r.startedAt),
                        padding: EdgeInsets.fromLTRB(4, i == 0 ? 4 : 16, 4, 6),
                      ),
                    _tile(r),
                  ],
                );
              },
            ),
    );
  }

  Widget _tile(DeliveryRecord r) {
    final l = L10n.of(context);
    final cs = Theme.of(context).colorScheme;
    final ml = MaterialLocalizations.of(context);
    final time = ml.formatTimeOfDay(TimeOfDay.fromDateTime(r.startedAt));
    final minutes = r.duration.inMinutes;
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
                  Text(
                    r.areaNames.join(' + '),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      _info(Icons.schedule, '$time · ${l.minutes(minutes)}'),
                      _info(
                        Icons.check_circle_outline,
                        l.deliveredCount(r.done),
                        color: cs.primary,
                      ),
                      if (r.skipped > 0)
                        _info(
                          Icons.skip_next_outlined,
                          l.skippedCount(r.skipped),
                          color: cs.error,
                        ),
                      if (r.distanceM > 0)
                        _info(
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
              onPressed: () => _again(r),
              icon: const Icon(Icons.replay),
            ),
            PopupMenuButton<String>(
              onSelected: (_) => _delete(r),
              itemBuilder: (_) => [
                PopupMenuItem(value: 'delete', child: Text(l.delete)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(IconData icon, String text, {Color? color}) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(width: 3),
        Text(text, style: TextStyle(fontSize: 13, color: c)),
      ],
    );
  }
}
