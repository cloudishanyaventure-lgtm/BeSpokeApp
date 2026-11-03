import 'package:flutter/material.dart';

import '../api.dart';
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
  return d.year == now.year
      ? '${d.day} ${_months[d.month - 1]}'
      : formatDate(d);
}

/// `9:41 AM`
String formatTime(DateTime? d) {
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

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

  // One line always: in narrow tiles / large text it shrinks rather than
  // breaking mid-word ("BALAN-CE").
  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: Text(text.toUpperCase(), maxLines: 1, softWrap: false, style: microStyle(color: color)),
  );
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
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '·';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return (parts.first.characters.first + parts.last.characters.first)
        .toUpperCase();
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

/// White card, small radius, hairline border, no shadow. [tinted] swaps in the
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
    // Without a title the child gets the card's own constraints, so it can
    // fill a fixed-size cell (e.g. an Expanded image inside a grid tile).
    final body = Padding(
      padding: padding,
      child: title == null
          ? child
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title!, style: display(17))),
                    ?trailing,
                  ],
                ),
                const SizedBox(height: 12),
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
  'PENDING_APPROVAL' ||
  'CHANGES_REQUESTED' ||
  'PARTIALLY_PAID' ||
  'DRAFT' => warn,
  'OVERDUE' || 'LOST' || 'FAILED' => bad,
  'FINAL' || 'SENT' => terra,
  _ => inkMuted,
};

Color _statusBg(String status) => switch (status.toUpperCase()) {
  'APPROVED' || 'PAID' || 'SUBMITTED' || 'WON' => goodSoft,
  'PENDING_APPROVAL' ||
  'CHANGES_REQUESTED' ||
  'PARTIALLY_PAID' ||
  'DRAFT' => warnSoft,
  'OVERDUE' || 'LOST' || 'FAILED' => const Color(0xFFF8E7E6),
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
  _ =>
    status.isEmpty
        ? ''
        : status[0].toUpperCase() +
              status.substring(1).toLowerCase().replaceAll('_', ' '),
};

/// Stadium status chip. Pass [label] to override the derived wording
/// (invoice `SENT` reads "Unpaid", quote `SENT` reads "Awaiting review").
class StatusPill extends StatelessWidget {
  final String status;
  final String? label;
  const StatusPill(this.status, {super.key, this.label});

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    // Long labels ("Awaiting your approval") ellipsize instead of pushing
    // the row they sit in off-screen.
    constraints: const BoxConstraints(maxWidth: 170),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _statusBg(status),
        borderRadius: pillRadius,
      ),
      child: Text(
        (label ?? statusLabel(status)).toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: microStyle(color: statusColor(status), weight: FontWeight.w700),
      ),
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
    children: [MicroLabel(label), const SizedBox(height: 8), child],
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
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                const SizedBox(width: 8),
              ],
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

/// Approve + request-changes pair. Side by side when both labels fit,
/// stacked (primary on top) on narrow phones instead of truncating.
class DecisionButtons extends StatelessWidget {
  final Widget primary;
  final Widget secondary;
  const DecisionButtons({super.key, required this.primary, required this.secondary});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth >= 400 * MediaQuery.textScalerOf(context).scale(1)
        ? Row(children: [
            Expanded(child: secondary),
            const SizedBox(width: 12),
            Expanded(child: primary),
          ])
        : Column(children: [primary, const SizedBox(height: 10), secondary]),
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

/// User-facing text for any caught error: server messages pass through,
/// everything else (parse errors, platform failures) gets a calm generic line.
String userMessage(Object? e) => e is ApiException
    ? e.message
    : 'Something went wrong. Please try again.';

/// Centres [child] when there is room and scrolls when there isn't
/// (keyboard up, short Expanded, large text).
class _FitCenter extends StatelessWidget {
  final Widget child;
  const _FitCenter({required this.child});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => !box.hasBoundedHeight
        ? Center(child: child)
        : SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: box.maxWidth),
              child: Center(child: child),
            ),
          ),
  );
}

class ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorView(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) => _FitCenter(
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
            OutlineButton(
              label: 'Try again',
              onPressed: onRetry,
              expand: false,
            ),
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
  Widget build(BuildContext context) => _FitCenter(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 58,
            width: 58,
            decoration: const BoxDecoration(
              color: surfaceTint,
              shape: BoxShape.circle,
            ),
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
  final String? avatarUrl;
  final String section;
  final VoidCallback? onAvatarTap;
  final VoidCallback? onBell;
  final VoidCallback? onOrders;
  final bool bellDot;

  /// Extra action before the bell (the Explore city chip).
  final Widget? extra;

  const BeSpokeAppBar({
    super.key,
    this.name = '',
    this.avatarUrl,
    this.section = '',
    this.onAvatarTap,
    this.onBell,
    this.onOrders,
    this.bellDot = false,
    this.extra,
  });

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 64,
    backgroundColor: bg,
    elevation: 0,
    scrolledUnderElevation: 0,
    titleSpacing: 20,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (section.isNotEmpty)
          Text(
            'BESPOKE STUDIO',
            maxLines: 1,
            style: microStyle(color: terraDeep).copyWith(fontSize: 10.5, letterSpacing: 1.2),
          ),
        Text(
          section.isEmpty ? 'BeSpoke' : section,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: display(20, color: ink),
        ),
      ],
    ),
    actions: [
      ?extra,
      if (onOrders != null)
        IconButton(
          tooltip: 'Your orders',
          onPressed: onOrders,
          icon: const Icon(Icons.inventory_2_outlined, size: 20),
        ),
      IconButton(
        tooltip: bellDot ? 'Notifications, unread updates' : 'Notifications',
        onPressed: onBell,
        icon: Badge(
          isLabelVisible: bellDot,
          smallSize: 6,
          backgroundColor: terra,
          child: const Icon(Icons.notifications_none_rounded, size: 22),
        ),
      ),
      IconButton(
        tooltip: 'Your account',
        onPressed: onAvatarTap,
        icon: (avatarUrl ?? '').isEmpty
            ? InitialsAvatar(name, radius: 16)
            : ClipOval(
                child: Image.network(
                  fileUrl(avatarUrl),
                  width: 32,
                  height: 32,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => InitialsAvatar(name, radius: 16),
                ),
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
    tooltip: 'Message your designer',
    onPressed: onPressed,
    backgroundColor: terra,
    foregroundColor: Colors.white,
    elevation: 3,
    shape: const CircleBorder(),
    child: const Icon(Icons.chat_bubble_outline_rounded, size: 22),
  );
}

/// A studio's own accreditations ("COA registered · IIID member"); nothing
/// when the studio hasn't filled them in, so no unbacked claim is shown.
class Accreditation extends StatelessWidget {
  final String? text;
  const Accreditation(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.workspace_premium_outlined, size: 15, color: terraDeep),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(text!, maxLines: 2, overflow: TextOverflow.ellipsis, style: bodyText(12.5, color: terraDeep)),
        ),
      ]),
    );
  }
}

/// "★ 4.6 (38)" from customer reviews; "New studio" before the first one.
class StudioRating extends StatelessWidget {
  final double? rating;
  final int? count;
  final double size;
  const StudioRating(this.rating, this.count, {super.key, this.size = 13});

  @override
  Widget build(BuildContext context) => rating == null
      ? Text('New studio', style: bodyText(size, color: inkFaint, weight: FontWeight.w600))
      : Semantics(
          label: 'Rated ${rating!.toStringAsFixed(1)} out of 5 from ${count ?? 0} reviews',
          child: ExcludeSemantics(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.star_rounded, size: size + 3, color: warn),
              const SizedBox(width: 3),
              Text(rating!.toStringAsFixed(1), style: bodyText(size, color: ink, weight: FontWeight.w700)),
              if (count != null) Text(' ($count)', style: bodyText(size, color: inkFaint)),
            ]),
          ),
        );
}
