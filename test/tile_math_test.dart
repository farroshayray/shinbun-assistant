import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:haitatsu_navi/services/tile_math.dart';

void main() {
  test('tile Tokyo Station z15 sesuai standar slippy map', () {
    // 35.6812, 139.7671 -> z15 x=29105, y=12903
    expect(lonToTileX(139.7671, 15), 29105);
    expect(latToTileY(35.6812, 15), 12903);
  });

  test('z0 hanya satu tile', () {
    final t = tilesAround(const LatLng(35.68, 139.76), 2, maxZoom: 0);
    expect(t, [(z: 0, x: 0, y: 0)]);
  });

  test('jumlah tile radius 2 km masuk akal', () {
    final t = tilesAround(const LatLng(35.68, 139.76), 2, maxZoom: 15);
    expect(t.length, inInclusiveRange(30, 120));
    expect(t.where((e) => e.z == 15).length, inInclusiveRange(16, 49));
  });
}
