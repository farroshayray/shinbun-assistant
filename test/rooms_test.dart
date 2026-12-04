import 'package:flutter_test/flutter_test.dart';
import 'package:haitatsu_navi/services/rooms.dart';

void main() {
  test('nextRoomNumber menaikkan angka terakhir', () {
    expect(nextRoomNumber('101'), '102');
    expect(nextRoomNumber('109'), '110');
    expect(nextRoomNumber('203号'), '204号');
    expect(nextRoomNumber('203号室'), '204号室');
    expect(nextRoomNumber('A-9'), 'A-10');
    expect(nextRoomNumber('B棟305'), 'B棟306');
    expect(nextRoomNumber('009'), '010');
    expect(nextRoomNumber(''), '');
    expect(nextRoomNumber('管理人'), '');
  });

  test('roomRange membuat rentang kamar', () {
    expect(roomRange('101', '104'), ['101', '102', '103', '104']);
    expect(roomRange('A-1', 'A-3'), ['A-1', 'A-2', 'A-3']);
    expect(roomRange('201号', '203号'), ['201号', '202号', '203号']);
    expect(roomRange('105', '101'), isEmpty); // terbalik
    expect(roomRange('A-1', 'B-3'), isEmpty); // awalan beda
    expect(roomRange('1', '999'), isEmpty); // terlalu banyak
    expect(roomRange('abc', '102'), isEmpty);
  });
}
