import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _Destination {
  const _Destination({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

const _destinations = [
  _Destination(
    label: 'Library',
    icon: Icons.collections_bookmark_outlined,
  ),
  _Destination(label: 'Updates', icon: Icons.update_outlined),
  _Destination(label: 'History', icon: Icons.history),
  _Destination(label: 'Browse', icon: Icons.explore_outlined),
  _Destination(label: 'More', icon: Icons.more_horiz),
];

class AppShell extends StatelessWidget {
  const AppShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  void _selectDestination(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= 700;

        if (useRail) {
          return Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: navigationShell.currentIndex,
                  onDestinationSelected: _selectDestination,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final destination in _destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        label: Text(destination.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: navigationShell),
              ],
            ),
          );
        }

        return Scaffold(
          body: navigationShell,
          bottomNavigationBar: NavigationBar(
            selectedIndex: navigationShell.currentIndex,
            onDestinationSelected: _selectDestination,
            destinations: [
              for (final destination in _destinations)
                NavigationDestination(
                  key: ValueKey('nav-${destination.label.toLowerCase()}'),
                  icon: Icon(destination.icon),
                  label: destination.label,
                ),
            ],
          ),
        );
      },
    );
  }
}
