import 'package:flutter/material.dart';
import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_screen.dart';
import 'chat_screen.dart';
import 'consultation_screens.dart';
import 'designer_search_screen.dart';
import 'designs_screen.dart';
import 'documents_screen.dart';
import 'payments_screen.dart';
import 'proposals_screen.dart';
import 'workspace_screen.dart';
import 'orders_screen.dart';

class NotificationsScreen extends StatefulWidget {
  final Future<List<AppNotification>> Function() loadNotifications;
  final Future<void> Function(int) readNotification;
  final Future<void> Function() readAll;
  const NotificationsScreen({
    super.key,
    this.loadNotifications = Api.notifications,
    this.readNotification = Api.markNotificationRead,
    this.readAll = Api.markNotificationsRead,
  });
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification>? items;
  String? error;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await widget.loadNotifications();
      if (mounted) {
        setState(() {
          items = rows;
          error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (items != null) {
        // The list is already on screen; just say the refresh failed.
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(userMessage(e))));
      } else {
        setState(() {
          error = userMessage(e);
        });
      }
    }
  }

  Future<void> open(AppNotification item) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      // Best-effort: a failed mark-read must not block opening the update.
      final read = widget.readNotification(item.id).catchError((Object _) {});
      final link = Uri.tryParse(item.link);
      final local =
          link != null &&
          (!link.hasAuthority || link.host == Uri.parse(apiBase).host);
      // Shop orders belong to the account, not a project ("Payment received" may link one order).
      final accountWide = local && RegExp(r'^/my/orders(/\d+)?$').hasMatch(link.path);
      final leadId = local
          ? int.tryParse(link.queryParameters['leadId'] ?? '')
          : null;
      final project = Api.contexts.value
          .where((p) => p.leadId == leadId)
          .firstOrNull;
      final booking = local
          ? int.tryParse(
              RegExp(r'^/my/consultations/(\d+)$').firstMatch(link.path)?[1] ??
                  '',
            )
          : null;
      // Designer-flow links may carry no leadId: they then open in the
      // selected project, and a booking from another project shows its error.
      final designerFlow =
          local && (booking != null || link.path == '/my/designers');
      // A resource ID or the currently selected lead does not identify this update's project.
      final canRoute = accountWide || project != null || designerFlow;
      if (project != null) await Api.selectProject(project);
      if (!mounted) return;
      final page = booking != null && canRoute
          ? BookingLinkScreen(id: booking)
          : switch (canRoute ? (accountWide ? '/my/orders' : link?.path) : null) {
              '/my/designers' => const DesignerSearchScreen(),
              '/my' || '/my/journey' => const ProjectsScreen(),
              '/my/designs' || '/my/drawings' => const DesignsScreen(),
              '/my/payments' => const PaymentsScreen(),
              '/my/proposals' => const ProposalsScreen(),
              '/my/messages' => const ChatScreen(),
              '/my/requirements' => const BriefScreen(),
              '/my/orders' => const OrdersScreen(),
              '/my/workspace' => const DocumentsScreen(),
              _ => null,
            };
      if (page == null) {
        // No in-app destination for this link — show the update itself.
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(item.title),
            content: Text(item.body),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      } else {
        final bare =
            page is DesignsScreen ||
            page is PaymentsScreen ||
            page is ProjectsScreen;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => bare
                ? Scaffold(
                    appBar: AppBar(title: const Text('Project update')),
                    body: page,
                  )
                : page,
          ),
        );
      }
      await read;
      if (mounted) await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(userMessage(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        TextButton(
          onPressed: busy || !(items?.any((n) => !n.isRead) ?? false)
              ? null
              : () async {
                  setState(() => busy = true);
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await widget.readAll();
                    await load();
                  } catch (e) {
                    messenger.showSnackBar(
                      SnackBar(content: Text(userMessage(e))),
                    );
                  } finally {
                    if (mounted) setState(() => busy = false);
                  }
                },
          child: const Text('Mark all read'),
        ),
      ],
    ),
    body: RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          Text('A little closer to home.', style: display(27)),
          const SizedBox(height: 8),
          Text(
            'Updates from your studio and your orders.',
            style: bodyText(13),
          ),
          if (items == null && error != null)
            SizedBox(height: 320, child: ErrorView(error!, onRetry: load)),
          if (items == null && error == null)
            const SizedBox(height: 320, child: LoadingView()),
          if (items?.isEmpty == true)
            const Padding(
              padding: EdgeInsets.only(top: 40),
              child: EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'You’re all caught up.',
                message: 'Updates from your studio and your orders land here.',
              ),
            ),
          for (final item in items ?? <AppNotification>[])
            Card(
              margin: const EdgeInsets.only(top: 12),
              child: ListTile(
                enabled: !busy,
                contentPadding: const EdgeInsets.all(14),
                leading: Icon(
                  item.isRead
                      ? Icons.check_circle_outline
                      : Icons.notifications_active_outlined,
                  color: terra,
                ),
                title: Text(item.title, style: display(16)),
                subtitle: Text(item.body, style: bodyText(12)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => open(item),
              ),
            ),
        ],
      ),
    ),
  );
}
