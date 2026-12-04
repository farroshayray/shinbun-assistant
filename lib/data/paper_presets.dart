/// Daftar koran Jepang siap pilih. Nama ditulis seperti di koran fisiknya
/// (nama merek tidak diterjemahkan); [romaji] membantu yang belum bisa
/// membaca kanji dan ditampilkan sebagai keterangan kecil.
class PaperPreset {
  const PaperPreset(this.name, this.romaji, this.color);
  final String name;
  final String romaji;
  final int color;
}

const paperPresets = <PaperPreset>[
  // Koran nasional (全国紙)
  PaperPreset('読売', 'Yomiuri', 0xFF1E5AA8),
  PaperPreset('朝日', 'Asahi', 0xFFD32F2F),
  PaperPreset('毎日', 'Mainichi', 0xFF00897B),
  PaperPreset('日経', 'Nikkei', 0xFFE76F51),
  PaperPreset('産経', 'Sankei', 0xFF5E35B1),
  // Koran blok / daerah (ブロック紙・地方紙)
  PaperPreset('東京', 'Tokyo Shimbun', 0xFF0277BD),
  PaperPreset('中日', 'Chunichi', 0xFF2E7D32),
  PaperPreset('北海道', 'Hokkaido Shimbun', 0xFF3949AB),
  PaperPreset('西日本', 'Nishinippon', 0xFF00695C),
  PaperPreset('神戸', 'Kobe Shimbun', 0xFF6D4C41),
  PaperPreset('京都', 'Kyoto Shimbun', 0xFF8D6E63),
  // Koran olahraga (スポーツ紙)
  PaperPreset('日刊スポーツ', 'Nikkan Sports', 0xFFFF7043),
  PaperPreset('スポニチ', 'Sponichi', 0xFFFBC02D),
  PaperPreset('報知', 'Hochi', 0xFFFB8C00),
  PaperPreset('サンスポ', 'Sanspo', 0xFF8E24AA),
  PaperPreset('デイリー', 'Daily Sports', 0xFFC2185B),
  PaperPreset('東スポ', 'Tokyo Sports', 0xFF455A64),
  // Lainnya
  PaperPreset('日刊工業', 'Nikkan Kogyo', 0xFF546E7A),
  PaperPreset('日経MJ', 'Nikkei MJ', 0xFFF06292),
  PaperPreset('赤旗', 'Akahata', 0xFFB71C1C),
  PaperPreset('聖教', 'Seikyo', 0xFF283593),
];

/// Koran awal untuk instalasi baru: 5 koran nasional.
List<PaperPreset> get defaultPapers => paperPresets.take(5).toList();
