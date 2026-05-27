import 'package:flutter/material.dart';
import 'dashboard/dashboard_screen.dart';
import 'games/game_hub_screen.dart';
import 'analytics/analytics_screen.dart';
import 'vault/vault_screen.dart';

/// Main shell with bottom navigation.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;

  final _pages = const <Widget>[
    DashboardScreen(),
    GameHubScreen(),
    AnalyticsScreen(),
    VaultScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded, size: 28),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.videogame_asset_rounded, size: 28),
            label: 'Games',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.bar_chart_rounded, size: 28),
            label: 'Progress',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.lock_rounded, size: 28),
            label: 'Vault',
          ),
        ],
      ),
    );
  }
}
