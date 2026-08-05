import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_screen.dart';
import 'payments_screen.dart';
import 'projects_screen.dart';
import 'terms_screen.dart';

/// Account — MOBILE_APP.md §3h.

const _supportEmail = 'support@bespoke.in';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<User> _future = Api.me();
  late Future<Journey> _journey = Api.journey();

  void _reload() => setState(() {
        _future = Api.me();
        _journey = Api.journey();
      });

  Future<void> _edit(User user) async {
    final updated = await showModalBottomSheet<User>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
        child: _EditSheet(user),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() => _future = Future.value(updated));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Details updated.')));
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
              child: Text('Close',
                  style: bodyText(15, color: inkMuted, weight: FontWeight.w600)),
            ),
          ],
        ),
      );

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sign out?'),
        content: Text(
          'You will need the password we emailed you to sign back in.',
          style: bodyText(14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Cancel',
                style: bodyText(15, color: inkMuted, weight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Sign out',
                style: bodyText(15, color: bad, weight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await Api.logout();
    if (!mounted) return;
    restartToOnboarding(context);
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
                  snap.hasError ? '${snap.error}' : 'Could not load your account.',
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
                      InitialsAvatar(user.name, radius: 46),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: GestureDetector(
                          onTap: () => _edit(user),
                          child: Container(
                            height: 32,
                            width: 32,
                            decoration: BoxDecoration(
                              color: terra,
                              shape: BoxShape.circle,
                              border: Border.all(color: bg, width: 2.5),
                            ),
                            child: const Icon(Icons.edit_outlined,
                                size: 15, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(user.name, style: display(26), textAlign: TextAlign.center),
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
                icon: Icons.assignment_outlined,
                label: 'My brief',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const BriefScreen())),
              ),
              const Divider(height: 1, indent: 50),
              _MenuRow(
                icon: Icons.credit_card_outlined,
                label: 'Payments',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const _PaymentsPage())),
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
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const TermsScreen())),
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
            ]),
            const SizedBox(height: 26),
            FutureBuilder<Journey>(
              future: _journey,
              builder: (context, jsnap) {
                if (jsnap.connectionState == ConnectionState.waiting) {
                  return const SectionCard(
                    title: 'Your design journey',
                    child: SizedBox(height: 90, child: LoadingView()),
                  );
                }
                // The journey lives on My Projects too — a failure here can
                // stay quiet rather than double up the error.
                if (!jsnap.hasData) return const SizedBox.shrink();
                return SectionCard(
                  title: 'Your design journey',
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                  child: JourneyTimelineView(journey: jsnap.data!),
                );
              },
            ),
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
              Icon(Icons.chevron_right_rounded,
                  size: 20, color: color == ink ? inkFaint : color),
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
  late String? _city = cities.contains(widget.user.city) ? widget.user.city : null;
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
      setState(() => _error = 'Your name cannot be empty.');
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
        _error = '$e';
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
                  onChanged: (value) => setState(() => _city = value),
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
