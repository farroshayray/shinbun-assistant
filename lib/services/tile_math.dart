import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

typedef TileXYZ = ({int z, int x, int y});

int lonToTileX(double lon, int z) =>
    ((lon + 180) / 360 * (1 << z)).floor().clamp(0, (1 << z) - 1);

int latToTileY(double lat, int z) {
  final r = lat * math.pi / 180;
  final y = (1 - math.log(math.tan(r) + 1 / math.cos(r)) / math.pi) / 2;
  return (y * (1 << z)).floor().clamp(0, (1 << z) - 1);
}

/// Semua tile (z, x, y) yang menutupi lingkaran berjari-jari [radiusKm]
/// di sekitar [center], dari [minZoom] sampai [maxZoom].
List<TileXYZ> tilesAround(
  LatLng center,
  double radiusKm, {
  int minZoom = 0,
  int maxZoom = 15,
}) {
  final dLat = radiusKm / 111.32;
  final dLon = radiusKm / (111.32 * math.cos(center.latitude * math.pi / 180));
  final south = (center.latitude - dLat).clamp(-85.0, 85.0);
  final north = (center.latitude + dLat).clamp(-85.0, 85.0);
  final west = center.longitude - dLon;
  final east = center.longitude + dLon;

  final result = <TileXYZ>[];
  for (var z = minZoom; z <= maxZoom; z++) {
    final x0 = lonToTileX(west, z), x1 = lonToTileX(east, z);
    final y0 = latToTileY(north, z), y1 = latToTileY(south, z);
    for (var x = x0; x <= x1; x++) {
      for (var y = y0; y <= y1; y++) {
        result.add((z: z, x: x, y: y));
      }
    }
  }
  return result;
}
