import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme.dart';
import '../../providers/home_provider.dart';
import '../../providers/shell_controller.dart';
import '../../widgets/glimpse_logo.dart';
import '../collections/collections_screen.dart';
import '../discover/discover_screen.dart';
import '../home/home_screen.dart';
import '../profile/profile_screen.dart';
import '../upload/upload_screen.dart';

typedef _NavData = ({IconData icon, IconData selected, String label});

class MainShell extends StatelessWidget {
  const MainShell({super.key});

  static const _pages = <Widget>[HomeScreen(), DiscoverScreen(), UploadScreen(), CollectionsScreen(), ProfileScreen()];
  static const _items = <_NavData>[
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
        bottomNavigationBar: _GlimpseBottomBar(
          index: index,
          items: _items,
          onSelect: (i) => _select(context, i),
          onUpload: () => _select(context, ShellController.upload),
        ),
      );
    }
    return Scaffold(
      body: Row(children: [
        SafeArea(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(right: BorderSide(color: AppColors.border)),
            ),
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

/// Bottom navigation with four destinations and the Upload action promoted to
/// a floating action button in the centre, slightly above the bar.
class _GlimpseBottomBar extends StatelessWidget {
  const _GlimpseBottomBar({
    required this.index,
    required this.items,
    required this.onSelect,
    required this.onUpload,
  });

  final int index;
  final List<_NavData> items;
  final ValueChanged<int> onSelect;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: 86 + bottomInset,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // The bar itself.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              height: 66 + bottomInset,
              padding: EdgeInsets.only(bottom: bottomInset),
              decoration: const BoxDecoration(
                color: AppColors.deepNavy,
                border: Border(top: BorderSide(color: AppColors.border)),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(color: Color(0x66000000), blurRadius: 24, offset: Offset(0, -6)),
                ],
              ),
              child: Row(children: [
                Expanded(child: _BottomNavItem(data: items[0], selected: index == 0, onTap: () => onSelect(0))),
                Expanded(child: _BottomNavItem(data: items[1], selected: index == 1, onTap: () => onSelect(1))),
                // Space reserved for the FAB.
                const SizedBox(width: 78),
                Expanded(child: _BottomNavItem(data: items[3], selected: index == 3, onTap: () => onSelect(3))),
                Expanded(child: _BottomNavItem(data: items[4], selected: index == 4, onTap: () => onSelect(4))),
              ]),
            ),
          ),
          // A soft magenta halo that lifts the FAB off the bar.
          Positioned(
            top: 0,
            child: IgnorePointer(
              child: Container(
                width: 132,
                height: 92,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      AppColors.vibrantMagenta.withValues(alpha: index == 2 ? 0.28 : 0.16),
                      AppColors.vibrantMagenta.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: _UploadFab(active: index == 2, onTap: onUpload),
          ),
        ],
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({required this.data, required this.selected, required this.onTap});

  final _NavData data;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.softPink : AppColors.mutedLavender;
    return Semantics(
      button: true,
      selected: selected,
      label: data.label,
      child: Tooltip(
        message: data.label,
        waitDuration: const Duration(milliseconds: 500),
        child: Material(
          color: Colors.transparent,
          child: InkResponse(
            onTap: onTap,
            radius: 34,
            splashColor: AppColors.vibrantMagenta.withValues(alpha: 0.16),
            highlightColor: AppColors.vibrantMagenta.withValues(alpha: 0.08),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                decoration: BoxDecoration(
                  color: selected ? AppColors.vibrantMagenta.withValues(alpha: 0.16) : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(selected ? data.selected : data.icon, color: color, size: 23),
              ),
              const SizedBox(height: 3),
              Text(
                data.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 0.1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: color,
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The Upload action: a circular purple-to-magenta FAB with a white plus icon
/// and a soft glow that gets stronger while the Upload tab is open.
class _UploadFab extends StatelessWidget {
  const _UploadFab({required this.active, required this.onTap});

  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Upload an image',
      child: Tooltip(
        message: 'Upload',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppColors.brandGradient,
                border: Border.all(
                  color: AppColors.offWhite.withValues(alpha: active ? 0.9 : 0.22),
                  width: active ? 2 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.vibrantMagenta.withValues(alpha: active ? 0.55 : 0.38),
                    blurRadius: active ? 30 : 22,
                    spreadRadius: active ? 4 : 1,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: AppColors.royalPurple.withValues(alpha: 0.30),
                    blurRadius: 42,
                    spreadRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(Icons.add_rounded, color: AppColors.offWhite, size: 31),
            ),
          ),
        ),
      ),
    );
  }
}
