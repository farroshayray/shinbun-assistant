import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import 'companies_page.dart';
import 'history_page.dart';
import 'map_search_page.dart';
import 'settings_page.dart';
import 'today_page.dart';

/// Kerangka utama: bottom bar 5 menu. IndexedStack menjaga posisi tiap tab.
class ShellPage extends StatefulWidget {
  const ShellPage({super.key});

  @override
  State<ShellPage> createState() => _ShellPageState();
}

class _ShellPageState extends State<ShellPage> {
  int _tab = 0;
  // Tab peta baru dibangun saat pertama dibuka (peta cukup berat).
  final Set<int> _visited = {0};

  void _go(int i) => setState(() {
    _tab = i;
    _visited.add(i);
  });

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final pages = <Widget>[
      TodayPage(onGoCompanies: () => _go(1)),
      const CompaniesPage(),
      const MapSearchPage(),
      const HistoryPage(),
      const SettingsPage(),
    ];
    return PopScope(
      // Tombol kembali di tab lain → kembali ke Beranda dulu.
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(0);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _tab,
          children: [
            for (var i = 0; i < pages.length; i++)
              _visited.contains(i) ? pages[i] : const SizedBox.shrink(),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: _go,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home_rounded),
              label: l.tabHome,
            ),
            NavigationDestination(
              icon: const Icon(Icons.storefront_outlined),
              selectedIcon: const Icon(Icons.storefront),
              label: l.tabCompanies,
            ),
            NavigationDestination(
              icon: const Icon(Icons.map_outlined),
              selectedIcon: const Icon(Icons.map),
              label: l.tabMap,
            ),
            NavigationDestination(
              icon: const Icon(Icons.history_outlined),
              selectedIcon: const Icon(Icons.history),
              label: l.tabHistory,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: l.settings,
            ),
          ],
        ),
      ),
    );
  }
}
