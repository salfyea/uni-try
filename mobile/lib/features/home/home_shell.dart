import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';

final _tabs = [
  (path: '/home', label: 'Beranda', art: Sprites.home),
  (path: '/explore', label: 'Jelajah', art: Sprites.compass),
  (path: '/schedule', label: 'Jadwal', art: Sprites.calendar),
  (path: '/passport', label: 'Passport', art: Sprites.stamp),
  (path: '/profile', label: 'Profil', art: Sprites.user),
];

/// Kerangka lima tab dengan navigasi bawah berikon pixel.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final index = _tabs.indexWhere((t) => location.startsWith(t.path));
    return Scaffold(
      body: child,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.hue.line, width: 1.5)),
        ),
        child: NavigationBar(
          selectedIndex: index < 0 ? 0 : index,
          onDestinationSelected: (i) => context.go(_tabs[i].path),
          destinations: [
            for (final t in _tabs)
              NavigationDestination(
                icon: Opacity(
                  opacity: 0.55,
                  child: PixelSprite(t.art, pixel: 2),
                ),
                selectedIcon: PixelSprite(t.art, pixel: 2),
                label: t.label,
              ),
          ],
        ),
      ),
    );
  }
}
