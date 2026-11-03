import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_screen.dart';
import 'documents_screen.dart';
import 'payments_screen.dart';
import 'orders_screen.dart';
import 'terms_screen.dart';

/// Account — MOBILE_APP.md §3h.

const _supportEmail = 'contact@bespokedesign.in';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<User> _future = Api.me();

  void _reload() => setState(() {
    _future = Api.me();
  });

  Future<void> _edit(User user) async {
    final updated = await showModalBottomSheet<User>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: _EditSheet(user),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _future = Future.value(updated);
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Details updated.')));
  }

  void _support() => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Help & support'),
      content: Text(
        'Write to $_supportEmail and a studio coordinator replies within one '
        'business day.\n\nFor anything about the design itself, message your '
        'designer in chat — that reaches them fastest.',
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(const ClipboardData(text: _supportEmail));
            if (!dialogContext.mounted) return;
            Navigator.of(dialogContext).pop();
            ScaffoldMessenger.of(dialogContext).showSnackBar(
              const SnackBar(content: Text('$_supportEmail copied.')),
            );
          },
          child: const Text('Copy address'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(
            'Close',
            style: bodyText(15, color: inkMuted, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Future<void> _signOut({bool everywhere = false}) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(everywhere ? 'Sign out of all devices?' : 'Sign out?'),
        content: Text(
          everywhere
              ? 'This signs you out here, on the website and on any other phone. You will need a verification code to sign back in.'
              : 'You will need a verification code to sign back in.',
          style: bodyText(14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: bodyText(15, color: inkMuted, weight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Sign out',
              style: bodyText(15, color: bad, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // The root session listener clears all private routes.
    await Api.signOut(everywhere: everywhere);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: terra,
      onRefresh: () async {
        _reload();
        try {
          await _future;
        } catch (_) {
          // the FutureBuilder renders the error
        }
      },
      child: FutureBuilder<User>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return _scroll(const [SizedBox(height: 380, child: LoadingView())]);
          }
          if (snap.hasError || !snap.hasData) {
            return _scroll([
              SizedBox(
                height: 380,
                child: ErrorView(
                  snap.hasError
                      ? userMessage(snap.error)
                      : 'Could not load your account.',
                  onRetry: _reload,
                ),
              ),
            ]);
          }
          final user = snap.data!;
          final detail = [
            if (user.phone != null && user.phone!.isNotEmpty) user.phone!,
            if (user.city != null && user.city!.isNotEmpty) user.city!,
          ].join(' · ');

          return _scroll([
            const SizedBox(height: 12),
            Center(
              child: Column(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if ((user.avatarUrl ?? '').isNotEmpty)
                        ClipRRect(
                          borderRadius: cardRadius,
                          child: Image.network(
                            fileUrl(user.avatarUrl),
                            width: 92,
                            height: 92,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                InitialsAvatar(user.name, radius: 46),
                          ),
                        )
                      else
                        InitialsAvatar(user.name, radius: 46),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Tooltip(
                          message: 'Edit details',
                          child: Material(
                            color: terra,
                            shape: const CircleBorder(side: BorderSide(color: bg, width: 2.5)),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _edit(user),
                              child: const SizedBox(
                                height: 36,
                                width: 36,
                                child: Icon(Icons.edit_outlined, size: 16, color: Colors.white),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    user.name,
                    style: display(26),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(user.email, style: bodyText(14)),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(detail, style: bodyText(13, color: inkFaint)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 32),
            _menuGroup([
              _MenuRow(
                icon: Icons.local_shipping_outlined,
                label: 'My orders',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const OrdersScreen())),
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.assignment_outlined,
                label: 'My brief',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const BriefScreen())),
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.description_outlined,
                label: 'Documents',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const DocumentsScreen()),
                ),
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.credit_card_outlined,
                label: 'Payments',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const _PaymentsPage()),
                ),
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.help_outline_rounded,
                label: 'Help & support',
                onTap: _support,
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.gavel_rounded,
                label: 'Terms of Use',
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const TermsScreen())),
              ),
            ]),
            const SizedBox(height: 14),
            _menuGroup([
              _MenuRow(
                icon: Icons.logout_rounded,
                label: 'Sign out',
                color: bad,
                onTap: _signOut,
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.devices_rounded,
                label: 'Sign out of all devices',
                color: bad,
                onTap: () => _signOut(everywhere: true),
              ),
            ]),
          ]);
        },
      ),
    );
  }

  Widget _scroll(List<Widget> children) => ListView(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
    children: children,
  );

  Widget _menuGroup(List<Widget> rows) => ClipRRect(
    borderRadius: cardRadius,
    child: Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: cardRadius,
        border: Border.all(color: line),
      ),
      child: Column(children: rows),
    ),
  );
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;
  const _MenuRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = ink,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      child: Row(
        children: [
          Icon(icon, size: 19, color: color == ink ? inkMuted : color),
          const SizedBox(width: 15),
          Expanded(
            child: Text(
              label,
              style: bodyText(14.5, color: color, weight: FontWeight.w500),
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: color == ink ? inkFaint : color,
          ),
        ],
      ),
    ),
  );
}

/// Thin wrapper: PaymentsScreen is a bare tab body, so give it its own
/// scaffold when pushed from the menu. A plain back-arrow app bar rather than
/// BeSpokeAppBar — that one has no back affordance (its leading slot is the
/// avatar), which would strand the user here.
class _PaymentsPage extends StatelessWidget {
  const _PaymentsPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      title: Text('Payments', style: display(18)),
    ),
    body: const PaymentsScreen(),
  );
}

class _EditSheet extends StatefulWidget {
  final User user;
  const _EditSheet(this.user);

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _name = TextEditingController(text: widget.user.name);
  late final _phone = TextEditingController(text: widget.user.phone ?? '');
  late String? _city = cities.contains(widget.user.city)
      ? widget.user.city
      : null;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() { _error = 'Your name cannot be empty.'; });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final updated = await Api.updateMe(
        name: name,
        phone: _phone.text.trim(),
        city: _city,
      );
      if (!mounted) return;
      Navigator.of(context).pop(updated);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = userMessage(e);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Edit your details', style: display(21)),
          const SizedBox(height: 6),
          Text('Your designer uses these to reach you.', style: bodyText(13.5)),
          const SizedBox(height: 20),
          LabeledField(
            'Full name',
            child: TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
          ),
          const SizedBox(height: 16),
          LabeledField(
            'Phone',
            child: TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(hintText: '98xxxxxxxx'),
            ),
          ),
          const SizedBox(height: 16),
          LabeledField(
            'City',
            child: DropdownButtonFormField<String>(
              initialValue: _city,
              isExpanded: true,
              hint: Text('Select a city', style: bodyText(15, color: inkFaint)),
              style: bodyText(15, color: ink),
              icon: const Icon(Icons.expand_more_rounded, color: inkMuted),
              items: [
                for (final city in cities)
                  DropdownMenuItem(value: city, child: Text(city)),
              ],
              onChanged: (value) => setState(() { _city = value; }),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: bodyText(13, color: bad)),
          ],
          const SizedBox(height: 22),
          PrimaryButton(label: 'Save changes', busy: _busy, onPressed: _save),
        ],
      ),
    ),
  );
}

/// Support tab: the same help content and copy action as the live
/// Profile → Help & support dialog, shown as a page.
/// Support tab. Contact details come from /api/public/support-contact (only
/// the keys the admin has set); the email fallback keeps it usable offline.
class SupportView extends StatefulWidget {
  final VoidCallback? onMessageDesigner;
  final Future<SupportContact> Function()? load;
  const SupportView({super.key, this.onMessageDesigner, this.load});

  @override
  State<SupportView> createState() => _SupportViewState();
}

class _SupportViewState extends State<SupportView> {
  static const _fallback = SupportContact(email: _supportEmail);
  late final Future<SupportContact> _contact = (widget.load ?? Api.supportContact)();

  @override
  Widget build(BuildContext context) => FutureBuilder<SupportContact>(
    future: _contact,
    builder: (context, snap) {
      final c = snap.data ?? _fallback;
      final email = c.email ?? _supportEmail;
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        children: [
          SectionCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'Write to $email and a studio coordinator replies within one '
                'business day.\n\nFor anything about the design itself, message your '
                'designer in chat — that reaches them fastest.',
                style: bodyText(14, color: ink),
              ),
              if (c.hours != null) ...[
                const SizedBox(height: 12),
                Row(children: [
                  const Icon(Icons.schedule_rounded, size: 16, color: terra),
                  const SizedBox(width: 8),
                  Expanded(child: Text(c.hours!, style: bodyText(13.5, color: ink))),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Email us',
            icon: Icons.mail_outline_rounded,
            onPressed: () => openExternal(context, 'mailto:$email'),
          ),
          if (c.phone != null) ...[
            const SizedBox(height: 10),
            OutlineButton(
              label: 'Call ${c.phone}',
              icon: Icons.call_outlined,
              onPressed: () => openExternal(context, telUrl(c.phone!)),
            ),
          ],
          if (c.whatsapp != null) ...[
            const SizedBox(height: 10),
            OutlineButton(
              label: 'WhatsApp us',
              icon: Icons.chat_outlined,
              onPressed: () => openExternal(context, whatsAppUrl(c.whatsapp!)),
            ),
          ],
          const SizedBox(height: 10),
          OutlineButton(
            label: 'Copy email address',
            icon: Icons.copy_rounded,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: email));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$email copied.')));
            },
          ),
          if (widget.onMessageDesigner != null) ...[
            const SizedBox(height: 10),
            OutlineButton(
              label: 'Message your designer',
              icon: Icons.forum_outlined,
              onPressed: widget.onMessageDesigner,
            ),
          ],
        ],
      );
    },
  );
}
