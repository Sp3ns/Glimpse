import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/home_provider.dart';
import '../../providers/shell_controller.dart';
import '../../widgets/glimpse_logo.dart';
import '../collections/collections_screen.dart';
import '../discover/discover_screen.dart';
import '../home/home_screen.dart';
import '../profile/profile_screen.dart';
import '../upload/upload_screen.dart';

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _pages = <Widget>[HomeScreen(), DiscoverScreen(), UploadScreen(), CollectionsScreen(), ProfileScreen()];
  static const _items = <({IconData icon, IconData selected, String label})>[
    (icon: Icons.home_outlined, selected: Icons.home_rounded, label: 'Home'),
    (icon: Icons.explore_outlined, selected: Icons.explore_rounded, label: 'Discover'),
    (icon: Icons.add_circle_outline, selected: Icons.add_circle_rounded, label: 'Upload'),
    (icon: Icons.collections_bookmark_outlined, selected: Icons.collections_bookmark_rounded, label: 'Collections'),
    (icon: Icons.person_outline, selected: Icons.person_rounded, label: 'Profile'),
  ];

  void _select(BuildContext context, int i) {
    context.read<ShellController>().select(i);
    if (i == ShellController.home) context.read<HomeProvider>().refreshRecommendations();
  }

  @override
  Widget build(BuildContext context) {
    final shell = context.watch<ShellController>();
    final index = shell.index;
    final wide = MediaQuery.sizeOf(context).width >= 840;
    // IndexedStack keeps each tab's state (e.g. an unfinished upload).
    final content = IndexedStack(index: index, children: _pages);
    if (!wide) {
      return Scaffold(
        body: content,
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => _select(context, i),
          destinations: [
            for (final i in _items) NavigationDestination(icon: Icon(i.icon), selectedIcon: Icon(i.selected), label: i.label),
          ],
        ),
      );
    }
    return Scaffold(
      body: Row(children: [
        SafeArea(
          child: NavigationRail(
            selectedIndex: index,
            onDestinationSelected: (i) => _select(context, i),
            labelType: NavigationRailLabelType.all,
            leading: const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: GlimpseLogo(size: 40)),
            destinations: [
              for (final i in _items)
                NavigationRailDestination(icon: Icon(i.icon), selectedIcon: Icon(i.selected), label: Text(i.label)),
            ],
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1200), child: content),
          ),
        ),
      ]),
    );
  }
}
