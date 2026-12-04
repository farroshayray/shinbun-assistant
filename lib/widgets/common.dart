import 'dart:io';

import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../services/geo.dart';

/// Chip daftar koran: "読売 ×1".
class PaperChips extends StatelessWidget {
  const PaperChips(
      {super.key, required this.papers, required this.types, this.big = false});
  final Map<int, int> papers;
  final List<NewspaperType> types;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final t in types) t.id: t};
    final entries = papers.entries.where((e) => e.value > 0).toList();
    if (entries.isEmpty) {
      return const Text('(belum ada koran)',
          style: TextStyle(color: Colors.black45));
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final e in entries)
          Container(
            padding: EdgeInsets.symmetric(
                horizontal: big ? 12 : 8, vertical: big ? 6 : 3),
            decoration: BoxDecoration(
              color: Color(byId[e.key]?.color ?? 0xFF607D8B),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${byId[e.key]?.name ?? '?'} ×${e.value}',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: big ? 20 : 13),
            ),
          ),
      ],
    );
  }
}

/// Gambar dari path relatif folder aplikasi.
class LocalImage extends StatelessWidget {
  const LocalImage(this.rel,
      {super.key, this.fit = BoxFit.cover, this.width, this.height});
  final String rel;
  final BoxFit fit;
  final double? width, height;

  @override
  Widget build(BuildContext context) => Image.file(
        File(AppDb.instance.abs(rel)),
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => Container(
          width: width,
          height: height,
          color: Colors.grey.shade300,
          child: const Icon(Icons.broken_image),
        ),
      );
}

class SideBadge extends StatelessWidget {
  const SideBadge(this.side, {super.key, this.big = false});
  final Side? side;
  final bool big;

  @override
  Widget build(BuildContext context) {
    if (side == null) {
      return Text('?', style: TextStyle(fontSize: big ? 28 : 14));
    }
    final left = side == Side.left;
    final color = left ? Colors.deepPurple : Colors.teal.shade700;
    return Container(
      padding: EdgeInsets.symmetric(
          horizontal: big ? 16 : 8, vertical: big ? 8 : 2),
      decoration: BoxDecoration(
          color: color, borderRadius: BorderRadius.circular(big ? 12 : 6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (left)
          Icon(Icons.arrow_back, color: Colors.white, size: big ? 36 : 14),
        Text(side!.label,
            style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: big ? 30 : 12)),
        if (!left)
          Icon(Icons.arrow_forward, color: Colors.white, size: big ? 36 : 14),
      ]),
    );
  }
}

Future<bool> confirm(BuildContext context, String msg) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(msg),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Ya')),
        ],
      ),
    ) ??
    false;

Future<String?> promptText(BuildContext context, String title,
    {String initial = '', String hint = ''}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
        onSubmitted: (v) => Navigator.pop(c, v.trim()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Batal')),
        FilledButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: const Text('Simpan')),
      ],
    ),
  );
}

void toast(BuildContext context, String msg) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
