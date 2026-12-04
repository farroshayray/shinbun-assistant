import 'package:flutter/material.dart';

import '../data/db.dart';
import '../data/models.dart';
import '../data/paper_presets.dart';
import '../l10n/app_localizations.dart';
import '../widgets/color_picker.dart';
import '../widgets/common.dart';
import '../widgets/papers_editor.dart';
import 'company_page.dart';

/// Ringkasan satu perusahaan untuk daftar.
class _CompanyInfo {
  _CompanyInfo(this.company, this.areas, this.houses);
  final Company company;
  final int areas;
  final int houses;
}

/// Tab Perusahaan: daftar perusahaan/agen koran.
class CompaniesPage extends StatefulWidget {
  const CompaniesPage({super.key});

  @override
  State<CompaniesPage> createState() => _CompaniesPageState();
}

class _CompaniesPageState extends State<CompaniesPage> {
  final db = AppDb.instance;
  List<_CompanyInfo> _data = [];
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
    final companies = await db.companies();
    final areas = await db.areas();
    final stops = await db.allStops();
    final areaCompany = {for (final a in areas) a.id!: a.companyId};
    final data = [
      for (final c in companies)
        _CompanyInfo(
          c,
          areas.where((a) => a.companyId == c.id).length,
          stops.where((s) => s.active && areaCompany[s.areaId] == c.id).length,
        ),
    ];
    if (!mounted) return;
    setState(() {
      _data = data;
      _loading = false;
    });
  }

  Future<void> _add() async {
    final id = await createCompany(
      context,
      usedColors: _data.map((d) => d.company.color).toSet(),
    );
    if (id == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CompanyPage(companyId: id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.companies)),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'addCompany',
        onPressed: _add,
        icon: const Icon(Icons.add_business_outlined),
        label: Text(l.addCompany),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _data.isEmpty
          ? EmptyState(
              icon: Icons.storefront_outlined,
              title: l.companiesEmptyTitle,
              body: l.companiesEmptyBody,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
              children: [
                for (final d in _data) ...[
                  CompanyCard(
                    company: d.company,
                    subtitle: l.companyStats(d.areas, d.houses),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CompanyPage(companyId: d.company.id!),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
    );
  }
}

/// Kartu perusahaan dengan lencana warna & inisial.
class CompanyCard extends StatelessWidget {
  const CompanyCard({
    super.key,
    required this.company,
    required this.subtitle,
    this.onTap,
  });
  final Company company;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CompanyBadge(company),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      company.name,
                      style: tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: tt.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: cs.outline),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lencana bulat berwarna dengan huruf pertama nama perusahaan.
class CompanyBadge extends StatelessWidget {
  const CompanyBadge(this.company, {super.key, this.size = 44});
  final Company company;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bg = Color(company.color);
    final initial = company.name.trim().isEmpty
        ? '?'
        : String.fromCharCode(company.name.trim().runes.first);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: onColor(bg),
          fontSize: size * 0.45,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Buat perusahaan baru: nama → pilih koran (preset terpilih otomatis).
/// Mengembalikan id perusahaan atau null bila dibatalkan.
Future<int?> createCompany(
  BuildContext context, {
  Set<int> usedColors = const {},
}) async {
  final l = L10n.of(context);
  final db = AppDb.instance;
  final name = await promptText(context, l.companyNew, hint: l.companyHint);
  if (name == null || name.isEmpty || !context.mounted) return null;
  final color = colorPalette.firstWhere(
    (c) => !usedColors.contains(c),
    orElse: () => colorPalette.first,
  );
  final id = await db.saveCompany(Company(name: name, color: color));
  if (!context.mounted) return id;
  final picked = await pickPaperPresets(
    context,
    preselected: defaultPapers,
    title: l.choosePapersTitle,
  );
  for (final p in picked ?? const <PaperPreset>[]) {
    await db.savePaper(
      NewspaperType(
        companyId: id,
        name: p.name,
        romaji: p.romaji,
        color: p.color,
      ),
    );
  }
  return id;
}
