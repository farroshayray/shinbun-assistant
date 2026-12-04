import 'package:flutter/material.dart';

import '../app_settings.dart';
import '../l10n/app_localizations.dart';
import '../services/location_service.dart';
import '../services/offline_tiles.dart';
import '../services/photo_service.dart';
import '../services/tile_math.dart';
import 'common.dart';

/// Alur "Download peta sekitar saya": baca GPS -> pilih radius -> unduh.
/// Mengembalikan true bila ada tile yang tersimpan.
Future<bool> downloadMapAroundMe(BuildContext context) async {
  final l = L10n.of(context);
  final issue = await LocationService.ensurePermission();
  if (issue != null) {
    if (context.mounted) toast(context, locationIssueText(l, issue));
    return false;
  }
  if (!context.mounted) return false;
  toast(context, l.searchingGps);
  final me = await LocationService.current();
  if (!context.mounted) return false;
  if (me == null) {
    toast(context, l.gpsNotFound);
    return false;
  }

  // Pilih radius. Perkiraan ukuran ±70 KB per tile (area kota padat).
  final radius = await showDialog<double>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.dlTitle),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: HintText(
            l.dlBody(
              '${me.latitude.toStringAsFixed(5)}, '
              '${me.longitude.toStringAsFixed(5)}',
            ),
          ),
        ),
        for (final km in [1, 2, 3, 5])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, km.toDouble()),
            child: Row(
              children: [
                const Icon(Icons.radar, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l.dlRadius(km),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
                Text(
                  '±${formatBytes(tilesAround(me, km.toDouble(), maxZoom: OfflineTileStore.maxZoom).length * 70 * 1024)}',
                  style: TextStyle(
                    color: Theme.of(c).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );
  if (radius == null || !context.mounted) return false;

  final progress = ValueNotifier<(int, int)>((0, 0));
  var cancelled = false;
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: Text(l.dlProgress),
      content: ValueListenableBuilder<(int, int)>(
        valueListenable: progress,
        builder: (_, v, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
            const SizedBox(height: 8),
            Text(v.$2 == 0 ? l.preparing : l.tilesProgress(v.$1, v.$2)),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => cancelled = true, child: Text(l.cancel)),
      ],
    ),
  );

  String msg;
  var ok = false;
  try {
    final bytes = await OfflineTileStore.instance.downloadAround(
      me,
      radius,
      onProgress: (d, t) => progress.value = (d, t),
      isCancelled: () => cancelled,
    );
    ok = await OfflineTileStore.instance.hasTiles();
    msg = cancelled
        ? l.dlCancelled
        : bytes == 0
        ? l.dlAlready
        : l.dlDone(formatBytes(bytes));
  } catch (e) {
    msg = errorText(l, e);
  }
  if (context.mounted) {
    Navigator.of(context, rootNavigator: true).pop(); // tutup dialog progres
    toast(context, msg);
  }
  return ok;
}
