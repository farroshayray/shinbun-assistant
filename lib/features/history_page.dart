import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../widgets/common.dart';
import 'delivery_cards.dart';

/// Riwayat: satu daftar berurutan waktu (terbaru dulu), berisi catatan
/// selesai dan progres belum selesai (bisa langsung dilanjutkan).
/// Dengan [areaId]: hanya catatan yang melibatkan wilayah itu.
class HistoryPage extends StatefulWidget {
  const HistoryPage({
    super.key,
    this.areaId,
    this.title,
    this.onlyUnfinished = false,
  });
  final int? areaId;

  /// Hanya progres belum selesai (dari "Lihat semua" di Beranda).
  final bool onlyUnfinished;

  /// Judul AppBar (default: "Riwayat").
  final String? title;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final db = AppDb.instance;
  List<DeliveryRecord> _records = [];
  Map<int, List<ZoneProgress>> _zones = {};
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
    final id = widget.areaId;
    var r = id == null ? await db.deliveries() : await db.deliveriesOfArea(id);
    if (widget.onlyUnfinished) {
      r = [
        for (final x in r)
          if (x.unfinished) x,
      ];
    }
    final zones = await loadZoneProgress(r);
    if (!mounted) return;
    setState(() {
      _records = r;
      _zones = zones;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final single = widget.areaId != null;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title ?? l.tabHistory)),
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
                // Dikelompokkan per hari aktivitas terakhir (urutan daftar).
                final newDay =
                    i == 0 ||
                    !DateUtils.isSameDay(
                      _records[i - 1].finishedAt,
                      r.finishedAt,
                    );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (newDay)
                      SectionHeader(
                        MaterialLocalizations.of(
                          context,
                        ).formatFullDate(r.finishedAt),
                        padding: EdgeInsets.fromLTRB(4, i == 0 ? 4 : 16, 4, 6),
                      ),
                    DeliveryCard(
                      record: r,
                      showAreas: !single,
                      zones: _zones[r.id],
                    ),
                  ],
                );
              },
            ),
    );
  }
}
