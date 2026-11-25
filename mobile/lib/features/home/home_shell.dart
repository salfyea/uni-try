import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const _tabs = [
  (path: '/home', label: 'Beranda', icon: Icons.home_outlined),
  (path: '/explore', label: 'Jelajah', icon: Icons.search),
  (path: '/schedule', label: 'Jadwal', icon: Icons.event_outlined),
  (path: '/passport', label: 'Passport', icon: Icons.approval_outlined),
  (path: '/profile', label: 'Profil', icon: Icons.person_outline),
];

/// Kerangka lima tab dengan navigasi bawah.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final index = _tabs.indexWhere((t) => location.startsWith(t.path));
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: index < 0 ? 0 : index,
        onDestinationSelected: (i) => context.go(_tabs[i].path),
        destinations: [
          for (final t in _tabs)
            NavigationDestination(icon: Icon(t.icon), label: t.label),
        ],
      ),
    );
  }
}
