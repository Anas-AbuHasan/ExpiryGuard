import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import 'brand_mark.dart';

class ShellDestination {
  const ShellDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
    this.mobileLabel,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
  final String? mobileLabel;
}

/// Lets any page jump to another tab (e.g. dashboard "view all").
class NavController extends ChangeNotifier {
  int _index = 0;
  int get index => _index;

  void go(int i) {
    if (i == _index) return;
    _index = i;
    notifyListeners();
  }
}

/// Bottom navigation on phones, side navigation on wide screens.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.workspace,
    required this.destinations,
  });

  final String workspace;

  final List<ShellDestination> destinations;

  static const double wideBreakpoint = 800;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => NavController(),
      child: Consumer<NavController>(
        builder: (context, nav, _) {
          final wide = MediaQuery.sizeOf(context).width >= wideBreakpoint;
          final body = IndexedStack(
            index: nav.index,
            children: [for (final d in destinations) d.page],
          );

          if (wide) {
            return Scaffold(
              body: SafeArea(
                child: Row(
                  children: [
                    _WorkspaceMenu(
                      workspace: workspace,
                      destinations: destinations,
                      nav: nav,
                    ),
                    Expanded(child: body),
                  ],
                ),
              ),
            );
          }

          return Scaffold(
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    decoration: const BoxDecoration(
                      color: AppColors.ink,
                      border: Border(bottom: BorderSide(color: AppColors.line)),
                    ),
                    child: Row(
                      children: [
                        const BrandMark(size: 30),
                        const SizedBox(width: 8),
                        const BrandWordmark(size: 17),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            workspace,
                            textAlign: TextAlign.end,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: body),
                ],
              ),
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: nav.index,
              onDestinationSelected: nav.go,
              destinations: [
                for (final d in destinations)
                  NavigationDestination(
                    icon: GoldIcon(d.icon, size: 34),
                    selectedIcon: GoldIcon(
                      d.selectedIcon,
                      size: 34,
                      selected: true,
                    ),
                    label: d.mobileLabel ?? d.label,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _WorkspaceMenu extends StatelessWidget {
  const _WorkspaceMenu({
    required this.workspace,
    required this.destinations,
    required this.nav,
  });

  final String workspace;
  final List<ShellDestination> destinations;
  final NavController nav;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.panel),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: 216,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 24, 14, 16),
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: const BrandMark(size: 42),
                title: const BrandWordmark(size: 17),
                subtitle: Text(
                  workspace,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
              const SizedBox(height: 24),
              for (final (index, destination) in destinations.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: ListTile(
                    selected: index == nav.index,
                    selectedTileColor: AppColors.brand.withValues(alpha: .16),
                    selectedColor: AppColors.goldLight,
                    textColor: AppColors.ivory,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: GoldIcon(
                      index == nav.index
                          ? destination.selectedIcon
                          : destination.icon,
                      size: 35,
                      selected: index == nav.index,
                    ),
                    title: Text(destination.label),
                    onTap: () => nav.go(index),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
