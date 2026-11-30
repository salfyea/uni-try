import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../onboarding/app_tour.dart';

final _tabs = [
  (path: '/home', label: 'Beranda', art: Sprites.home),
  (path: '/explore', label: 'Jelajah', art: Sprites.compass),
  (path: '/schedule', label: 'Jadwal', art: Sprites.calendar),
  (path: '/passport', label: 'Passport', art: Sprites.stamp),
  (path: '/profile', label: 'Profil', art: Sprites.user),
];

/// Kerangka lima tab dengan navigasi bawah berikon pixel. Pengguna baru melihat tur singkat
/// di Beranda yang menyorot tiap tab.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _keys = [for (final _ in _tabs) GlobalKey()];

  @override
  Widget build(BuildContext context) {
    final index = _tabs.indexWhere((t) => widget.location.startsWith(t.path));
    final tour = context.watch<AppTourGate>();
    return Stack(
      children: [
        Scaffold(
          body: widget.child,
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: context.hue.line, width: 1.5),
              ),
            ),
            child: NavigationBar(
              selectedIndex: index < 0 ? 0 : index,
              onDestinationSelected: (i) => context.go(_tabs[i].path),
              destinations: [
                for (var i = 0; i < _tabs.length; i++)
                  NavigationDestination(
                    key: _keys[i],
                    icon: Opacity(
                      opacity: 0.55,
                      child: PixelSprite(_tabs[i].art, pixel: 2),
                    ),
                    selectedIcon: PixelSprite(_tabs[i].art, pixel: 2),
                    label: _tabs[i].label,
                  ),
              ],
            ),
          ),
        ),
        if (tour.pending && widget.location.startsWith('/home'))
          Positioned.fill(
            child: AppTourOverlay(tabKeys: _keys, onDone: tour.dismiss),
          ),
      ],
    );
  }
}
