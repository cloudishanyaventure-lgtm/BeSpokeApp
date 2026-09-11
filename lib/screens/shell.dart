import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import 'notifications_screen.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'chat_screen.dart';
import 'designs_screen.dart';
import 'explore_screen.dart';
import 'profile_screen.dart';
import 'projects_screen.dart';

/// The signed-in scaffold: four tabs under one app bar, chat FAB on every tab.
/// Home is the shop (the old Explore); payments moved under Profile.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  User? _user;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    // Only the app-bar initials need this; a failure just leaves them blank.
    Api.me()
        .then((user) {
          if (mounted) setState(() => _user = user);
        })
        .catchError((_) {});
    Api.unreadNotificationCount()
        .then((count) {
          if (mounted) setState(() => _unreadNotifications = count);
        })
        .catchError((_) {});
  }

  Future<void> _showNotifications() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    // Badge only — a failed count refresh must stay silent.
    try {
      final count = await Api.unreadNotificationCount();
      if (mounted) setState(() => _unreadNotifications = count);
    } catch (_) {}
  }

  static const _tabs = [
    (label: 'Home', icon: Icons.home_outlined, active: Icons.home_rounded),
    (
      label: 'Designs',
      icon: Icons.grid_view_outlined,
      active: Icons.grid_view_rounded,
    ),
    (
      label: 'My Projects',
      icon: Icons.folder_outlined,
      active: Icons.folder_rounded,
    ),
    (
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      active: Icons.person_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: BeSpokeAppBar(
        name: _user?.name ?? '',
        onAvatarTap: () => setState(() => _tab = 3),
        bellDot: _unreadNotifications > 0,
        onBell: _showNotifications,
      ),
      body: IndexedStack(
        index: _tab,
        children: const [
          ExploreScreen(),
          DesignsScreen(),
          ProjectsScreen(),
          ProfileScreen(),
        ],
      ),
      floatingActionButton: ChatFab(
        onPressed: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const ChatScreen())),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: surface,
          border: Border(top: hairline),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _tab = i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            i == _tab ? _tabs[i].active : _tabs[i].icon,
                            size: 22,
                            color: i == _tab ? terra : inkFaint,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _tabs[i].label.toUpperCase(),
                            style: microStyle(
                              color: i == _tab ? terra : inkFaint,
                              weight: i == _tab
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ).copyWith(fontSize: 9.5, letterSpacing: 1.0),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
