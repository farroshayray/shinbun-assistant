import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:haitatsu_navi/services/geo.dart';

void main() {
  group('angleDiff', () {
    test('normalisasi', () {
      expect(angleDiff(0, 90), 90);
      expect(angleDiff(0, 270), -90);
      expect(angleDiff(350, 10), 20);
      expect(angleDiff(10, 350), -20);
      expect(angleDiff(0, 180), 180);
    });
  });

  group('sideFromHeadings', () {
    test('jalan ke utara', () {
      expect(sideFromHeadings(0, 90), Side.right);
      expect(sideFromHeadings(0, 270), Side.left);
    });
    test('jalan ke barat', () {
      expect(sideFromHeadings(270, 0), Side.right);
      expect(sideFromHeadings(270, 180), Side.left);
    });
    test('melewati 0 derajat', () {
      expect(sideFromHeadings(350, 60), Side.right);
      expect(sideFromHeadings(10, 300), Side.left);
    });
    test('ambigu (lurus depan/belakang)', () {
      expect(sideFromHeadings(0, 5), isNull);
      expect(sideFromHeadings(0, 178), isNull);
    });
  });

  group('sideOfPoint', () {
    const origin = LatLng(35.0, 139.0);
    test('jalan ke timur, rumah di utara = kiri', () {
      expect(sideOfPoint(origin, 90, const LatLng(35.0002, 139.0)), Side.left);
      expect(sideOfPoint(origin, 90, const LatLng(34.9998, 139.0)), Side.right);
    });
  });

  group('distance & bearing', () {
    test('1 derajat lintang ~ 111 km', () {
      final d = distanceM(const LatLng(0, 0), const LatLng(1, 0));
      expect(d, closeTo(111195, 100));
    });
    test('bearing ke timur = 90', () {
      expect(
        bearingDeg(const LatLng(0, 0), const LatLng(0, 1)),
        closeTo(90, 0.01),
      );
    });
    test('heading dari jejak', () {
      final track = [
        const LatLng(35.0, 139.0),
        const LatLng(35.0001, 139.0),
        const LatLng(35.0002, 139.0),
      ];
      expect(travelHeadingFromTrack(track)!, closeTo(0, 0.5));
      expect(travelHeadingFromTrack([track.first]), isNull);
    });
  });
}
