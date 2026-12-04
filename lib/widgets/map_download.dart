import 'package:flutter/material.dart';

import '../services/location_service.dart';
import '../services/offline_tiles.dart';
import '../services/photo_service.dart';
import '../services/tile_math.dart';
import 'common.dart';

/// Alur "Download peta sekitar saya": baca GPS -> pilih radius -> unduh.
/// Mengembalikan true bila ada tile yang tersimpan.
Future<bool> downloadMapAroundMe(BuildContext context) async {
  final err = await LocationService.ensurePermission();
  if (err != null) {
    if (context.mounted) toast(context, err);
    return false;
  }
  if (!context.mounted) return false;
  toast(context, 'Mencari posisi GPS…');
  final me = await LocationService.current();
  if (!context.mounted) return false;
  if (me == null) {
    toast(context, 'Posisi GPS tidak ditemukan. Coba di luar ruangan.');
    return false;
  }

  // Pilih radius. Perkiraan ukuran ±70 KB per tile (area kota padat).
  final radius = await showDialog<double>(
    context: context,
    builder: (c) => SimpleDialog(
      title: const Text('Download peta sekitar posisimu'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            'Posisi: ${me.latitude.toStringAsFixed(5)}, '
            '${me.longitude.toStringAsFixed(5)}\n'
            'Butuh internet sekali ini saja. Pilih jangkauan:',
            style: const TextStyle(fontSize: 13),
          ),
        ),
        for (final km in [1.0, 2.0, 3.0, 5.0])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(c, km),
            child: Text(
                'Radius ${km.toStringAsFixed(0)} km  '
                '(±${formatBytes(tilesAround(me, km, maxZoom: OfflineTileStore.maxZoom).length * 70 * 1024)})',
                style: const TextStyle(fontSize: 16)),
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
      title: const Text('Mengunduh peta…'),
      content: ValueListenableBuilder<(int, int)>(
        valueListenable: progress,
        builder: (_, v, _) => Column(mainAxisSize: MainAxisSize.min, children: [
          LinearProgressIndicator(value: v.$2 == 0 ? null : v.$1 / v.$2),
          const SizedBox(height: 8),
          Text(v.$2 == 0 ? 'Menyiapkan…' : '${v.$1} / ${v.$2} tile'),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => cancelled = true, child: const Text('Batal')),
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
        ? 'Dibatalkan (yang sudah terunduh tetap disimpan)'
        : bytes == 0
            ? 'Area ini sudah terunduh sebelumnya'
            : 'Peta terunduh (${formatBytes(bytes)}). Sekarang bisa offline.';
  } catch (e) {
    msg = 'Gagal mengunduh: $e';
  }
  if (context.mounted) {
    Navigator.of(context, rootNavigator: true).pop(); // tutup dialog progres
    toast(context, msg);
  }
  return ok;
}
