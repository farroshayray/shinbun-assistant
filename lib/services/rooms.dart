/// Pembantu nomor kamar untuk merekam apartemen dengan cepat.
library;

final _lastNumber = RegExp(r'(\d+)(?!.*\d)');

/// Nomor kamar berikutnya: angka terakhir dinaikkan satu, awalan/akhiran
/// dipertahankan. 101→102, 203号→204号, A-9→A-10, 009→010.
/// Tanpa angka sama sekali → '' (pengguna mengetik sendiri).
String nextRoomNumber(String room) {
  final m = _lastNumber.firstMatch(room);
  if (m == null) return '';
  final digits = m.group(1)!;
  final next = (int.parse(digits) + 1).toString().padLeft(digits.length, '0');
  return room.replaceRange(m.start, m.end, next);
}

/// Batas jumlah kamar sekali tambah rentang.
const maxRoomRange = 200;

/// Semua nomor kamar dari [from] sampai [to] (inklusif), mis. 101..105.
/// Awalan & akhiran keduanya harus sama ("A-1".."A-5"). Bila tidak valid,
/// terbalik, atau terlalu banyak (> [maxRoomRange]) → daftar kosong.
List<String> roomRange(String from, String to) {
  final a = _lastNumber.firstMatch(from.trim());
  final b = _lastNumber.firstMatch(to.trim());
  if (a == null || b == null) return const [];
  final f = from.trim(), t = to.trim();
  final prefix = f.substring(0, a.start), suffix = f.substring(a.end);
  if (t.substring(0, b.start) != prefix || t.substring(b.end) != suffix) {
    return const [];
  }
  final start = int.parse(a.group(1)!), end = int.parse(b.group(1)!);
  if (end < start || end - start + 1 > maxRoomRange) return const [];
  final width = a.group(1)!.length;
  return [
    for (var n = start; n <= end; n++)
      '$prefix${n.toString().padLeft(width, '0')}$suffix',
  ];
}
