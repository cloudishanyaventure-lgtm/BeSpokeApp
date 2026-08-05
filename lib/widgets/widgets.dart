import 'package:flutter/material.dart';

import '../theme.dart';

// ---- formatters -----------------------------------------------------------

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `12 Mar 2026`
String formatDate(DateTime? d) =>
    d == null ? '' : '${d.day} ${_months[d.month - 1]} ${d.year}';

/// `12 Mar` — drops the year for in-year dates.
String formatDay(DateTime? d) {
  if (d == null) return '';
  final now = DateTime.now();
  return d.year == now.year ? '${d.day} ${_months[d.month - 1]}' : formatDate(d);
}

/// `9:41 AM`
String formatTime(DateTime? d) {
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// `12 Mar 2026 · 9:41 AM`
String formatDateTime(DateTime? d) =>
    d == null ? '' : '${formatDate(d)} · ${formatTime(d)}';

/// Indian digit grouping: 12,34,567 (last three, then pairs).
String groupIndian(int value) {
  final negative = value < 0;
  final s = value.abs().toString();
  if (s.length <= 3) return negative ? '-$s' : s;
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[s.substring(s.length - 3)];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${negative ? '-' : ''}${parts.join(',')}';
}

/// `₹12,34,567` — whole rupees, the ledger never shows paise.
String formatMoney(num? amount) => '₹${groupIndian((amount ?? 0).round())}';

// ---- primitives -----------------------------------------------------------

/// Uppercase, tracked 11sp label above fields and section headers.
class MicroLabel extends StatelessWidget {
  final String text;
  final Color color;
  const MicroLabel(this.text, {super.key, this.color = inkFaint});

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: microStyle(color: color));
}

class MoneyText extends StatelessWidget {
  final num? amount;
  final double size;
  final Color color;
  final FontWeight weight;
  const MoneyText(
    this.amount, {
    super.key,
    this.size = 16,
    this.color = ink,
    this.weight = FontWeight.w600,
  });

  @override
  Widget build(BuildContext context) => Text(
        formatMoney(amount),
        style: display(size, color: color, weight: weight),
      );
}

class InitialsAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final Color background;
  final Color foreground;
  const InitialsAvatar(
    this.name, {
    super.key,
    this.radius = 18,
    this.background = surfaceTint,
    this.foreground = terra,
  });

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '·';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        backgroundColor: background,
        child: Text(
          initialsOf(name),
          style: display(radius * 0.72, color: foreground, weight: FontWeight.w600),
        ),
      );
}

/// White card, 16 radius, hairline border, no shadow. [tinted] swaps in the
/// blush inset colour used for banners and callouts.
class SectionCard extends StatelessWidget {
  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;
  final bool tinted;
  final Color? background;
  final VoidCallback? onTap;

  const SectionCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(18),
    this.tinted = false,
    this.background,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(child: Text(title!, style: display(17))),
                ?trailing,
              ],
            ),
            const SizedBox(height: 12),
          ],
          child,
        ],
      ),
    );
    return Material(
      color: background ?? (tinted ? surfaceTint : surface),
      borderRadius: cardRadius,
      child: InkWell(
        onTap: onTap,
        borderRadius: cardRadius,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: cardRadius,
            border: Border.all(color: tinted ? const Color(0xFFF3DED4) : line),
          ),
          child: body,
        ),
      ),
    );
  }
}

/// Colour a status string reads in — also used for the plain status lines
/// on the designs grid.
Color statusColor(String status) => switch (status.toUpperCase()) {
      'APPROVED' || 'PAID' || 'SUBMITTED' || 'WON' => good,
      'PENDING_APPROVAL' || 'CHANGES_REQUESTED' || 'PARTIALLY_PAID' || 'DRAFT' => warn,
      'OVERDUE' || 'LOST' => bad,
      'FINAL' || 'SENT' => terra,
      _ => inkMuted,
    };

Color _statusBg(String status) => switch (status.toUpperCase()) {
      'APPROVED' || 'PAID' || 'SUBMITTED' || 'WON' => goodSoft,
      'PENDING_APPROVAL' || 'CHANGES_REQUESTED' || 'PARTIALLY_PAID' || 'DRAFT' => warnSoft,
      'OVERDUE' || 'LOST' => const Color(0xFFF8E7E6),
      'FINAL' || 'SENT' => surfaceTint,
      _ => const Color(0xFFF4EEEB),
    };

/// Drawing statuses read from the customer's side: the studio's internal
/// APPROVED means the drawing now waits on *them*. Quote pills override
/// APPROVED via `quoteStatusLabel`.
String statusLabel(String status) => switch (status.toUpperCase()) {
      'WIP' => 'In progress',
      'PENDING_APPROVAL' => 'In studio review',
      'APPROVED' => 'Awaiting your approval',
      'FINAL' => 'Final',
      'CHANGES_REQUESTED' => 'Changes requested',
      'PARTIALLY_PAID' => 'Partially paid',
      'NEW_INQUIRY' => 'New inquiry',
      'SITE_VISIT' => 'Site visit',
      'PROPOSAL_SENT' => 'Proposal sent',
      _ => status.isEmpty
          ? ''
          : status[0].toUpperCase() + status.substring(1).toLowerCase().replaceAll('_', ' '),
    };

/// Stadium status chip. Pass [label] to override the derived wording
/// (invoice `SENT` reads "Unpaid", quote `SENT` reads "Awaiting review").
class StatusPill extends StatelessWidget {
  final String status;
  final String? label;
  const StatusPill(this.status, {super.key, this.label});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: _statusBg(status), borderRadius: pillRadius),
        child: Text(
          (label ?? statusLabel(status)).toUpperCase(),
          style: microStyle(color: statusColor(status), weight: FontWeight.w700),
        ),
      );
}

/// Uppercase micro-label stacked above a field — the form pattern in §3b/§3c.
class LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const LabeledField(this.label, {super.key, required this.child});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MicroLabel(label),
          const SizedBox(height: 8),
          child,
        ],
      );
}

// ---- buttons --------------------------------------------------------------

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool expand;
  final IconData? icon;

  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.busy = false,
    this.expand = true,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );
    final button = FilledButton(
      onPressed: busy ? null : onPressed,
      child: child,
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Deliberately not `OutlinedButton` — this is the stadium outline used across
/// the designs (the Flutter class of the old name was removed years ago).
class OutlineButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool expand;
  final IconData? icon;
  final Color color;

  const OutlineButton({
    super.key,
    required this.label,
    this.onPressed,
    this.expand = true,
    this.icon,
    this.color = ink,
  });

  @override
  Widget build(BuildContext context) {
    final button = OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(foregroundColor: color),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }
}

/// Circular hairline icon button — the call / message pair on the designer card.
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final Color color;
  const CircleIconButton(this.icon, {super.key, this.onPressed, this.color = ink});

  @override
  Widget build(BuildContext context) => Material(
        color: surface,
        shape: const CircleBorder(side: hairline),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(height: 42, width: 42, child: Icon(icon, size: 19, color: color)),
        ),
      );
}

// ---- states ---------------------------------------------------------------

class LoadingView extends StatelessWidget {
  final String? message;
  const LoadingView({super.key, this.message});

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              height: 26,
              width: 26,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: terra),
            ),
            if (message != null) ...[
              const SizedBox(height: 14),
              Text(message!, style: bodyText(13, color: inkFaint)),
            ],
          ],
        ),
      );
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorView(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline_rounded, color: bad, size: 30),
              const SizedBox(height: 14),
              Text(
                message,
                textAlign: TextAlign.center,
                style: bodyText(14, color: inkMuted),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 18),
                OutlineButton(label: 'Try again', onPressed: onRetry, expand: false),
              ],
            ],
          ),
        ),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 58,
                width: 58,
                decoration: const BoxDecoration(color: surfaceTint, shape: BoxShape.circle),
                child: Icon(icon, color: terra, size: 24),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: display(19)),
              if (message != null) ...[
                const SizedBox(height: 8),
                Text(message!, textAlign: TextAlign.center, style: bodyText(14)),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      );
}

// ---- chrome ---------------------------------------------------------------

/// The app bar every tab shares: initials avatar, BeSpoke wordmark, bell.
class BeSpokeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String name;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onBell;
  final bool bellDot;

  const BeSpokeAppBar({
    super.key,
    this.name = '',
    this.onAvatarTap,
    this.onBell,
    this.bellDot = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => AppBar(
        toolbarHeight: 64,
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        leadingWidth: 64,
        leading: Center(
          child: GestureDetector(
            onTap: onAvatarTap,
            child: InitialsAvatar(name, radius: 19),
          ),
        ),
        title: Text('BeSpoke', style: display(22, color: terra, weight: FontWeight.w600)),
        actions: [
          IconButton(
            onPressed: onBell,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded, color: ink),
                if (bellDot)
                  const Positioned(
                    right: -1,
                    top: -1,
                    child: CircleAvatar(radius: 4, backgroundColor: terra),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
        ],
      );
}

/// Terracotta chat FAB that floats on every tab.
class ChatFab extends StatelessWidget {
  final VoidCallback onPressed;
  const ChatFab({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) => FloatingActionButton(
        onPressed: onPressed,
        backgroundColor: terra,
        foregroundColor: Colors.white,
        elevation: 3,
        shape: const CircleBorder(),
        child: const Icon(Icons.chat_bubble_outline_rounded, size: 22),
      );
}
