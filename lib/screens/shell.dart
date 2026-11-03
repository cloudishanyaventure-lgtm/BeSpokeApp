import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'chat_screen.dart';
import 'site_visits_screen.dart';
import 'notifications_screen.dart';
import 'orders_tab.dart';
import 'profile_screen.dart';
import 'workspace_screen.dart';

/// Project-scoped children are recreated on selection; tab changes retain them.
class Shell extends StatefulWidget {
  const Shell({super.key, this.ordersBody, this.designsBody});

  final Widget? ordersBody;
  final Widget? designsBody;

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
    Api.selectedLeadId.addListener(_projectChanged);
    _refreshUser();
    _refreshUnread();
  }

  @override
  void dispose() {
    Api.selectedLeadId.removeListener(_projectChanged);
    super.dispose();
  }

  void _projectChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _refreshUser() async {
    try {
      final user = await Api.me();
      if (mounted) setState(() { _user = user; });
    } catch (_) {
      // Account details are secondary; session handling remains in Api.
    }
  }

  Future<void> _refreshUnread() async {
    try {
      final count = await Api.unreadNotificationCount();
      if (mounted) setState(() { _unreadNotifications = count; });
    } catch (_) {}
  }

  Future<void> _showNotifications() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
    if (mounted) await _refreshUnread();
  }

  Future<void> _showProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Your account')),
          body: const ProfileScreen(),
        ),
      ),
    );
    if (mounted) await _refreshUser();
  }

  @override
  Widget build(BuildContext context) {
    final selected = Api.selectedLeadId.value;
    final project = Api.contexts.value
        .where((p) => p.leadId == selected)
        .firstOrNull;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Scaffold(
      appBar: BeSpokeAppBar(
        name: _user?.name ?? '',
        avatarUrl: _user?.avatarUrl,
        // The design titles the Orders tab "Explore".
        // Design headers: Orders → "Explore" + city; My Designs → brand + label.
        section: switch (_tab) { 0 => 'Explore', 1 => '', _ => _tabs[_tab].$1 },
        extra: switch (_tab) {
          0 => const CityChip(),
          1 => Center(
            child: Text('MY DESIGNS', style: bodyText(12.5, color: ink, weight: FontWeight.w500, letterSpacing: 1.2)),
          ),
          _ => null,
        },
        onAvatarTap: _showProfile,
        bellDot: _unreadNotifications > 0,
        onBell: _showNotifications,
      ),
      body: Column(
        children: [
          if (project != null && _tab == 2)
            Material(
              color: bg,
              child: InkWell(
                onTap: Api.contexts.value.length > 1 ? () => showProjectSwitcher(context) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.home_work_outlined,
                        size: 16,
                        color: terra,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          project.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: bodyText(
                            12,
                            color: ink,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (Api.contexts.value.length > 1) ...[
                        Text(
                          'Switch',
                          style: bodyText(
                            12,
                            color: terra,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.unfold_more_rounded,
                          size: 16,
                          color: terra,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          Expanded(
            child: IndexedStack(
              key: ValueKey('${Api.sessionVersion}:$selected'),
              index: _tab,
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  AnimatedOpacity(
                    opacity: _tab == i ? 1 : 0,
                    duration: motion,
                    child: _body(i, selected),
                  ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: _tab == 1 && selected != null
          ? ChatFab(onPressed: _openChat)
          : null,
      bottomNavigationBar: Material(
        color: bg,
        child: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: hairline)),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  _destination(i, _tabs[i].$1, _tabs[i].$2, motion),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _tabs = [
    ('Home', Icons.home_outlined),
    ('My Designs', Icons.palette_outlined),
    ('Site Visit', Icons.calendar_month_outlined),
    ('Support', Icons.headset_mic_outlined),
  ];

  static const _noProject = EmptyState(
    icon: Icons.home_work_outlined,
    title: 'Your design journey starts here',
    message: 'Start your project to see its workspace.',
  );

  void _openChat() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const ChatScreen()));

  Widget _body(int tab, int? selected) => switch (tab) {
    0 => widget.ordersBody ?? const OrdersTab(),
    1 => widget.designsBody ?? (selected == null ? _noProject : const ProjectsScreen()),
    2 => selected == null
        ? _noProject
        : SiteVisitsScreen(leadId: selected, embedded: true),
    _ => SupportView(onMessageDesigner: selected == null ? null : _openChat),
  };

  Widget _destination(
    int index,
    String label,
    IconData icon,
    Duration motion,
  ) => Expanded(
    child: Semantics(
      selected: _tab == index,
      button: true,
      child: InkWell(
        onTap: () => setState(() { _tab = index; }),
        child: AnimatedContainer(
          duration: motion,
          padding: const EdgeInsets.symmetric(vertical: 12),
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(
                child: Icon(
                  icon,
                  size: 22,
                  color: _tab == index ? terraDeep : inkMuted,
                ),
              ),
              const SizedBox(height: 5),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label.toUpperCase(),
                  maxLines: 1,
                  softWrap: false,
                  style: microStyle(
                    color: _tab == index ? terraDeep : inkMuted,
                    weight: _tab == index ? FontWeight.w700 : FontWeight.w500,
                  ).copyWith(fontSize: 10, letterSpacing: 1),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
