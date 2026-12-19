import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_theme.dart';

/// Bottom-navigation shell hosting the five primary tabs.
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _tabs = [
    _TabSpec('/home', Icons.dashboard_outlined, Icons.dashboard, 'Home'),
    _TabSpec('/anatomy', Icons.accessibility_new_outlined, Icons.accessibility_new, 'Anatomy'),
    _TabSpec('/workouts', Icons.fitness_center_outlined, Icons.fitness_center, 'Workouts'),
    _TabSpec('/library', Icons.menu_book_outlined, Icons.menu_book, 'Library'),
    _TabSpec('/profile', Icons.person_outline, Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    // Map the active branch index to the tab's root location so nested
    // routes (detail screens) keep the tab bar visible with correct state.
    final activeIndex = shell.currentIndex;

    return Scaffold(
      body: shell,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: BottomNavigationBar(
          currentIndex: activeIndex,
          onTap: (index) => shell.goBranch(
            index,
            initialLocation: index == shell.currentIndex,
          ),
          items: [
            for (final (i, tab) in _tabs.indexed)
              BottomNavigationBarItem(
                icon: Icon(i == activeIndex ? tab.activeIcon : tab.icon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec(this.location, this.icon, this.activeIcon, this.label);
  final String location;
  final IconData icon;
  final IconData activeIcon;
  final String label;
}
