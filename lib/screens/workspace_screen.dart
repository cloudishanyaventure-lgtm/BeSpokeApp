import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_screen.dart';
import 'brief_wizard_screen.dart';
import 'chat_screen.dart';
import 'live_connect.dart';
import 'designs_screen.dart';
import 'discover_screens.dart' show openStudio;
import 'prd_screen.dart';
import 'proposals_screen.dart';
import 'schedule_screen.dart';
import 'site_visits_screen.dart';

/// One card's data: either a value or the error that stopped it. Cards load
/// independently — a failed request is never shown as "zero pending".
class Slot<T> {
  final T? value;
  final Object? error;
  const Slot(this.value, [this.error]);
  bool get ok => error == null;
}

Future<Slot<T>> _slot<T>(Future<T> f) =>
    f.then((v) => Slot<T>(v), onError: (Object e) => Slot<T>(null, e));

class WorkspaceData {
  final Journey journey;
  final Slot<RequirementForm?> form;
  final Slot<List<Quote>> quotes;
  final Slot<List<Invoice>> invoices;
  final Slot<List<Drawing>> drawings;
  final Slot<SiteVisitFeed> visits;
  final Slot<CustomerSchedule?> drawingSchedule;
  final Slot<CustomerSchedule?> executionSchedule;
  const WorkspaceData({
    required this.journey,
    required this.form,
    required this.quotes,
    required this.invoices,
    required this.drawings,
    required this.visits,
    required this.drawingSchedule,
    required this.executionSchedule,
  });

  int get awaiting =>
      drawings.value?.where((d) => d.status == 'APPROVED').length ?? 0;
  int get finals =>
      drawings.value?.where((d) => d.status == 'FINAL').length ?? 0;
  int get pendingQuotes =>
      quotes.value?.where((q) => q.status == 'SENT').length ?? 0;
  bool get prdAwaiting =>
      form.value?.raw['prdSentForReviewAt'] != null &&
      form.value?.raw['prdApprovedAt'] == null;
  Invoice? get nextDue => invoices.value
      ?.where((i) => i.balance > 0)
      .fold<Invoice?>(
        null,
        (a, i) =>
            a == null ||
                (i.dueDate ?? DateTime(9999)).isBefore(
                  a.dueDate ?? DateTime(9999),
                )
            ? i
            : a,
      );
  SiteVisit? get nextVisit {
    final now = DateTime.now();
    final upcoming =
        visits.value?.visits
            .where(
              (v) =>
                  v.status == 'SCHEDULED' &&
                  (v.scheduledAt?.isAfter(now) ?? false),
            )
            .toList()
          ?..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    return upcoming?.firstOrNull;
  }
}

/// My Designs — the selected project's workspace (Stitch "My Designs").
class ProjectsScreen extends StatefulWidget {
  final Future<WorkspaceData> Function(int leadId)? load;
  const ProjectsScreen({super.key, this.load});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

const _panel = Color(0xFFF3ECE8);
const _gold = Color(0xFFC9A27E);
const _pillNeutral = Color(0xFFF0EAE6);

class _ProjectsScreenState extends State<ProjectsScreen> {
  // Captured once: the Shell re-creates this widget on project switch.
  final int? _leadId = Api.selectedLeadId.value;
  late Future<WorkspaceData> _future = _load();

  @override
  void initState() {
    super.initState();
    briefVersion.addListener(_refresh);
  }

  @override
  void dispose() {
    briefVersion.removeListener(_refresh);
    super.dispose();
  }

  Future<WorkspaceData> _load() async {
    final lead = _leadId!;
    if (widget.load != null) return widget.load!(lead);
    final form = _slot(Api.requirementForm(leadId: lead));
    final quotes = _slot(Api.quotes());
    final invoices = _slot(Api.invoices());
    final drawings = _slot(Api.drawings(leadId: lead));
    final visits = _slot(Api.siteVisits(leadId: lead));
    final dSched = _slot(Api.schedule(execution: false, leadId: lead));
    final eSched = _slot(Api.schedule(execution: true, leadId: lead));
    return WorkspaceData(
      journey: await Api.journey(leadId: lead),
      form: await form,
      quotes: await quotes,
      invoices: await invoices,
      drawings: await drawings,
      visits: await visits,
      drawingSchedule: await dSched,
      executionSchedule: await eSched,
    );
  }

  Future<void> _refresh() async {
    final f = _load();
    setState(() { _future = f; });
    try {
      await f;
    } catch (_) {}
  }

  Future<void> _push(Widget page, {String? title}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => title == null
            ? page
            : Scaffold(
                appBar: AppBar(title: Text(title)),
                body: page,
              ),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_leadId == null) {
      return const EmptyState(
        icon: Icons.home_work_outlined,
        title: 'Your design journey starts here',
        message:
            'Start your project brief from the Orders tab to see its workspace.',
      );
    }
    return FutureBuilder<WorkspaceData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done && !snap.hasData) {
          return const LoadingView(message: 'Loading your project');
        }
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: _refresh);
        }
        final d = snap.data!;
        final project = Api.contexts.value
            .where((p) => p.leadId == _leadId)
            .firstOrNull;
        final palette = _palette(d.form.value);
        var i = 0;
        Widget enter(Widget child) => FadeSlideIn(index: i++, child: child);
        return RefreshIndicator(
          onRefresh: _refresh,
          color: terraDeep,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              enter(_Header(data: d, context: project)),
              const SizedBox(height: 24),
              enter(
                _StudioPanel(
                  journey: d.journey,
                  leadId: _leadId,
                  onChanged: _refresh,
                ),
              ),
              const SizedBox(height: 28),
              enter(_WorkspaceGrid(data: d, leadId: _leadId, push: _push)),
              if (palette.isNotEmpty) ...[
                const SizedBox(height: 20),
                enter(
                  _PalettePanel(
                    chips: palette,
                    onSpecBoard: () => _push(const BriefScreen()),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Brief finishes as palette chips; empty values omitted.
List<String> _palette(RequirementForm? f) =>
    [f?.colourPalette, f?.woodTone, f?.metalFinish, f?.flooringPreference]
        .whereType<String>()
        .where((v) => v.trim().isNotEmpty)
        .map(prettyValue)
        .toList();

/// Swatch colour: the option's hex (WOOD_TONE / METAL_FINISH `note`), else
/// a guess from the name for free text like the colour palette.
Color swatchFor(String finish) {
  if (hexArgb(finishHex(finish)) case final argb?) return Color(argb);
  final f = finish.toLowerCase();
  for (final (keys, color) in const [
    (['terracotta', 'rust', 'copper'], Color(0xFF8D4A2B)),
    (['brass', 'gold', 'champagne'], Color(0xFFC9A54A)),
    (['walnut', 'teak', 'oak', 'wood', 'cane'], Color(0xFF8A6243)),
    (['black', 'slate', 'basalt', 'charcoal', 'graphite'], Color(0xFF3A3533)),
    (['white', 'marble', 'calacatta', 'ivory', 'cream'], Color(0xFFE9E4DE)),
    (['grey', 'gray', 'concrete', 'stone'], Color(0xFF9B9590)),
    (['green', 'sage', 'olive'], Color(0xFF7D8B6A)),
    (['blue', 'indigo', 'navy'], Color(0xFF3F5A7A)),
  ]) {
    if (keys.any(f.contains)) return color;
  }
  return terra;
}

/// Shared project switcher sheet (My Designs header and the Shell).
Future<void> showProjectSwitcher(BuildContext context) async {
  final selected = await showModalBottomSheet<ProjectContext>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Text('Your projects', style: display(24)),
          const SizedBox(height: 16),
          for (final project in Api.contexts.value)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(project.name, style: bodyText(15, color: ink)),
              subtitle: Text(
                [
                  project.city,
                  project.studioName,
                ].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
              ),
              selected: project.leadId == Api.selectedLeadId.value,
              selectedColor: terra,
              trailing: project.leadId == Api.selectedLeadId.value
                  ? const Icon(Icons.check_rounded, color: terra)
                  : null,
              onTap: () => Navigator.pop(sheetContext, project),
            ),
        ],
      ),
    ),
  );
  if (selected == null || !context.mounted) return;
  try {
    await Api.selectProject(selected);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(userMessage(e))));
    }
  }
}

// ---- header -----------------------------------------------------------------

class _Header extends StatelessWidget {
  final WorkspaceData data;
  final ProjectContext? context;
  const _Header({required this.data, required this.context});

  @override
  Widget build(BuildContext ctx) {
    final lead = data.journey.lead;
    final form = data.form.value;
    final ref = lead == null ? null : '#BSP-${lead.id}';
    final name = context?.name ?? data.journey.project?.name ?? 'My project';
    final meta = [
      if (context?.city != null) context!.city!,
      [
        if (form?.totalAreaSqft != null)
          '${groupIndian(form!.totalAreaSqft!)} sq.ft',
        if (form?.spaceType != null) prettyValue(form!.spaceType!),
      ].join(' '),
    ].where((s) => s.isNotEmpty).join(' · ');
    final canSwitch = Api.contexts.value.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (lead != null)
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: const BoxDecoration(
                    color: _pillNeutral,
                    borderRadius: pillRadius,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: terraDeep,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          statusLabel(
                            data.journey.project?.stage ?? lead.status,
                          ).toUpperCase(),
                          overflow: TextOverflow.ellipsis,
                          style: microStyle(
                            color: ink,
                            weight: FontWeight.w700,
                          ).copyWith(fontSize: 10.5, letterSpacing: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const Spacer(),
            if (ref != null) ...[
              Text(
                ref,
                style: bodyText(
                  12,
                  color: ink,
                  weight: FontWeight.w600,
                  letterSpacing: 1,
                ),
              ),
              // The public, anonymised project page exists once the enquiry
              // becomes a project; until then there's nothing to share.
              if (data.journey.project case final project?) ...[
                const SizedBox(width: 6),
                Material(
                  color: _pillNeutral,
                  shape: const CircleBorder(),
                  child: IconButton(
                    tooltip: 'Share project',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.share_outlined, size: 18, color: ink),
                    onPressed: () => shareText(
                      ctx,
                      'My BeSpoke home in progress: https://bespokedesign.in/projects/${project.id}',
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(name, style: display(28, height: 1.2))),
            if (canSwitch)
              TextButton(
                onPressed: () => showProjectSwitcher(ctx),
                style: TextButton.styleFrom(foregroundColor: terraDeep),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'SWITCH',
                      style: microStyle(
                        color: terraDeep,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.unfold_more_rounded, size: 18),
                  ],
                ),
              ),
          ],
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.near_me_outlined, size: 15, color: terraDeep),
              const SizedBox(width: 6),
              Expanded(
                child: Text(meta, style: bodyText(14, color: inkMuted)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ---- studio & custodians ---------------------------------------------------------

class _StudioPanel extends StatelessWidget {
  final Journey journey;
  final int leadId;
  final Future<void> Function() onChanged;
  const _StudioPanel({
    required this.journey,
    required this.leadId,
    required this.onChanged,
  });

  Future<void> _rate(BuildContext context) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(leadId: leadId, current: journey.myReview),
    );
    if (saved == true) await onChanged();
  }

  /// "Req Callback" rings the project's studio (§3A); if a designer is
  /// already assigned the sheet offers chat instead.
  Future<void> _callback(BuildContext context) => ringDesigners(context);

  void _chat(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const ChatScreen()));

  @override
  Widget build(BuildContext context) {
    final c = journey.company;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      child: c == null
          ? Text(
              "We're matching you with a studio. Your team will appear here.",
              style: bodyText(14, color: ink),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'PROJECT STUDIO & CUSTODIANS',
                            style: microStyle(
                              color: _gold,
                            ).copyWith(fontSize: 10.5),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            // Studio page: portfolio, rating and its designs.
                            onTap: c.slug == null ? null : () => openStudio(context, c.slug!),
                            child: Row(
                              children: [
                                Flexible(child: Text(c.name, style: display(20))),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.verified,
                                  size: 18,
                                  color: _gold,
                                ),
                                if (c.slug != null)
                                  const Icon(Icons.chevron_right_rounded, size: 20, color: inkMuted),
                              ],
                            ),
                          ),
                          Accreditation(c.accreditation),
                          if (c.city != null || c.tagline != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              [c.tagline, c.city].whereType<String>().join(' · '),
                              style: bodyText(13.5, color: inkMuted),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Material(
                      color: surface,
                      borderRadius: const BorderRadius.all(Radius.circular(4)),
                      child: InkWell(
                        onTap: () => _rate(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 16,
                                color: _gold,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                c.rating == null
                                    ? 'Rate'
                                    : c.rating!.toStringAsFixed(1),
                                style: bodyText(
                                  14,
                                  color: ink,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (c.rating != null)
                                Text(
                                  ' (${c.ratingCount})',
                                  style: bodyText(11.5, color: inkMuted),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (journey.designer != null)
                  _Custodian(
                    p: journey.designer!,
                    fallbackTitle: 'Lead Designer',
                    icon: Icons.design_services_outlined,
                    onChat: () => _chat(context),
                  ),
                if (journey.siteManager != null)
                  _Custodian(
                    p: journey.siteManager!,
                    fallbackTitle: 'Lead Site Project Manager',
                    icon: Icons.engineering_outlined,
                    onChat: () => _chat(context),
                  ),
                if (c.phone != null || c.email != null)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                    color: const Color(0xFFEAE3DF),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.headset_mic_outlined,
                          size: 16,
                          color: _gold,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => openExternal(
                              context,
                              c.phone != null
                                  ? telUrl(c.phone!)
                                  : 'mailto:${c.email}',
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                'Direct Hotline · ${c.phone ?? c.email}',
                                style: bodyText(
                                  12.5,
                                  color: ink,
                                  weight: FontWeight.w600,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => _callback(context),
                          style: TextButton.styleFrom(
                            foregroundColor: terraDeep,
                          ),
                          child: Text(
                            'Req Callback',
                            style: bodyText(
                              12.5,
                              color: terraDeep,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Custodian extends StatelessWidget {
  final DesignerCard p;
  final String fallbackTitle;
  final IconData icon;
  final VoidCallback onChat;
  const _Custodian({
    required this.p,
    required this.fallbackTitle,
    required this.icon,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(10),
    color: surface,
    child: Row(
      children: [
        SizedBox(
          width: 56,
          height: 56,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(8)),
                child: SizedBox.expand(
                  child: (p.avatarUrl ?? '').isEmpty
                      ? ColoredBox(
                          color: _panel,
                          child: Center(
                            child: Text(
                              InitialsAvatar.initialsOf(p.name),
                              style: display(18, color: terraDeep),
                            ),
                          ),
                        )
                      : Image.network(
                          fileUrl(p.avatarUrl),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const ColoredBox(color: _panel),
                        ),
                ),
              ),
              Positioned(
                right: -3,
                bottom: -3,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: surface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 12, color: ink),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                style: bodyText(15.5, color: ink, weight: FontWeight.w500),
              ),
              Text(p.title ?? fallbackTitle, style: bodyText(13.5, color: ink)),
              if (p.registrationNo != null)
                Text(
                  'COA #${p.registrationNo}',
                  style: bodyText(
                    11.5,
                    color: inkMuted,
                    weight: FontWeight.w500,
                    letterSpacing: 0.6,
                  ),
                ),
            ],
          ),
        ),
        if (p.phone != null) ...[
          _SquareAction(
            tooltip: 'Call ${p.name}',
            icon: Icons.call_outlined,
            background: _pillNeutral,
            foreground: ink,
            onTap: () => openExternal(context, telUrl(p.phone!)),
          ),
          const SizedBox(width: 6),
        ],
        _SquareAction(
          tooltip: 'Message ${p.name}',
          icon: Icons.chat_outlined,
          background: terraDeep,
          foreground: Colors.white,
          onTap: onChat,
        ),
      ],
    ),
  );
}

class _SquareAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color background;
  final Color foreground;
  final VoidCallback onTap;
  const _SquareAction({
    required this.tooltip,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: background,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      child: InkWell(
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 20, color: foreground),
        ),
      ),
    ),
  );
}

/// Staggered entrance; instant when the OS asks for reduced motion.
class FadeSlideIn extends StatelessWidget {
  final int index;
  final Widget child;
  const FadeSlideIn({super.key, required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final start = (index * 0.08).clamp(0.0, 0.6);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: c),
      ),
      child: child,
    );
  }
}

class _ReviewSheet extends StatefulWidget {
  final int leadId;
  final StudioReview? current;
  const _ReviewSheet({required this.leadId, this.current});
  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  late int _stars = widget.current?.stars ?? 0;
  late final _comment = TextEditingController(text: widget.current?.comment);
  late bool _publicOk = widget.current?.publicOk ?? false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final text = _comment.text.trim();
      await Api.reviewStudio(
        _stars,
        comment: text.isEmpty ? null : text,
        leadId: widget.leadId,
        publicOk: _publicOk,
      );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      // 409: the studio hasn't accepted the project yet.
      if (mounted) setState(() { _error = e.message; });
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Rate your studio', style: display(22)),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var s = 1; s <= 5; s++)
              IconButton(
                tooltip: '$s star${s == 1 ? '' : 's'}',
                iconSize: 34,
                onPressed: () => setState(() { _stars = s; }),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Icon(
                    s <= _stars
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    key: ValueKey(s <= _stars),
                    color: terra,
                  ),
                ),
              ),
          ],
        ),
        TextField(
          controller: _comment,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Tell others about your experience (optional)',
          ),
        ),
        CheckboxListTile(
          value: _publicOk,
          onChanged: (v) => setState(() { _publicOk = v ?? false; }),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text('BeSpoke may show this review on the designer’s page', style: bodyText(14, color: ink)),
          subtitle: Text('Shown with your first name and initial. You can change this later.', style: bodyText(12.5)),
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: bodyText(13, color: bad)),
        ],
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'Save review',
          busy: _busy,
          onPressed: _stars == 0 ? null : _save,
        ),
      ],
    ),
  );
}

/// Indian short form: ₹6.2L, ₹1.2Cr; below a lakh, the full amount.
String compactMoney(num amount) {
  String trim(double v) => v.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
  if (amount >= 1e7) return '₹${trim(amount / 1e7)}Cr';
  if (amount >= 1e5) return '₹${trim(amount / 1e5)}L';
  return formatMoney(amount);
}

// ---- design workspace ------------------------------------------------------------

enum _Tone { neutral, money, soon, alert }

const _toneColors = {
  _Tone.neutral: (_pillNeutral, ink),
  _Tone.money: (Color(0xFFF6E1DA), terraDeep),
  _Tone.soon: (Color(0xFFFBE9C8), Color(0xFF7A4E0E)),
  _Tone.alert: (Color(0xFFFBE3E0), bad),
};

class _Binder {
  final IconData icon;
  final String title;
  final String description;
  final String? pill;
  final _Tone tone;
  final String footer;
  final VoidCallback onTap;
  const _Binder(
    this.icon,
    this.title,
    this.description,
    this.footer,
    this.onTap, {
    this.pill,
    this.tone = _Tone.neutral,
  });
}

const _failed = "Couldn't load · pull to retry";

class _WorkspaceGrid extends StatelessWidget {
  final WorkspaceData data;
  final int leadId;
  final Future<void> Function(Widget, {String? title}) push;
  const _WorkspaceGrid({
    required this.data,
    required this.leadId,
    required this.push,
  });

  List<_Binder> _binders() {
    final form = data.form.value;
    final prdSent = _instant(form?.raw['prdSentForReviewAt']);
    final prdDone = _instant(form?.raw['prdApprovedAt']);
    final invoices = data.invoices.value ?? const <Invoice>[];
    final paid = invoices.fold<double>(0, (s, i) => s + i.paid);
    final paidStages = invoices.where((i) => i.status == 'PAID').length;
    final due = data.nextDue;
    final visits = data.visits.value?.visits ?? const <SiteVisit>[];
    final photos = visits.fold<int>(0, (s, v) => s + v.photos.length);
    final next = data.nextVisit;
    final ds = data.drawingSchedule.value;
    final dsNext = ds?.items.where((i) => i.status != 'COMPLETED').toList()
      ?..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final es = data.executionSchedule.value;
    final esNext = es?.items.where((i) => i.status != 'COMPLETED').toList()
      ?..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final target =
        data.journey.project?.targetDate ?? calendarDate(es?.endDate);
    final drawings = data.drawings.value ?? const <Drawing>[];
    final awaiting = drawings.where((d) => d.status == 'APPROVED').toList();
    final finals = drawings.where((d) => d.status == 'FINAL').toList();

    return [
      _Binder(
        Icons.assignment_outlined,
        'My Design Brief',
        'Your vision questionnaire — household, rooms, style and finishes.',
        !data.form.ok
            ? _failed
            : form == null
            ? 'Not started yet'
            : [
                'Updated ${formatDay(form.updatedAt)}',
                if (form.rooms.isNotEmpty) '${form.rooms.length} Rooms',
              ].where((s) => s.trim() != 'Updated').join(' · '),
        () => push(const BriefScreen()),
        pill: form == null
            ? null
            : form.locked
            ? 'Locked & Approved'
            : form.approved
            ? 'Approved'
            : statusLabel(form.status),
      ),
      _Binder(
        Icons.fact_check_outlined,
        'My PRD (Specs Doc)',
        'Room-by-room specifications prepared by your studio.',
        !data.form.ok
            ? _failed
            : prdDone != null
            ? 'Approved ${formatDay(prdDone)}'
            : prdSent != null
            ? 'Shared ${formatDay(prdSent)} · Awaiting you'
            : 'Not shared yet',
        () => push(PrdScreen(leadId: leadId)),
        pill: prdDone != null
            ? 'Approved'
            : prdSent != null
            ? 'Review'
            : null,
        tone: prdSent != null && prdDone == null ? _Tone.alert : _Tone.neutral,
      ),
      _Binder(
        Icons.request_quote_outlined,
        'BOQ / Quotation',
        'Itemized bill of quantities and GST tax invoices.',
        !data.quotes.ok || !data.invoices.ok
            ? _failed
            : due != null
            ? 'Next due: ${compactMoney(due.balance)}${due.milestoneTitle == null ? '' : ' (${due.milestoneTitle})'}'
            : data.pendingQuotes > 0
            ? '${data.pendingQuotes} awaiting your review'
            : data.quotes.value!.isEmpty
            ? 'No quotations yet'
            : '${data.quotes.value!.length} quotation${data.quotes.value!.length == 1 ? '' : 's'}',
        () => push(const ProposalsScreen()),
        pill: paid > 0
            ? '${compactMoney(paid)}${paidStages > 0 ? ' · $paidStages Paid' : ''}'
            : null,
        tone: _Tone.money,
      ),
      _Binder(
        Icons.travel_explore_outlined,
        'Site Visits & Audits',
        'Site inspections, measurements and photo audits.',
        !data.visits.ok
            ? _failed
            : visits.isEmpty
            ? 'No visits yet'
            : '${visits.length} Visit${visits.length == 1 ? '' : 's'} Logged${photos > 0 ? ' · $photos Photo${photos == 1 ? '' : 's'}' : ''}',
        () => push(SiteVisitsScreen(leadId: leadId)),
        pill: next == null ? null : _when(next.scheduledAt!),
        tone: _Tone.soon,
      ),
      _Binder(
        Icons.view_week_outlined,
        'Drawing Schedule',
        'Delivery schedule for every drawing set.',
        !data.drawingSchedule.ok
            ? _failed
            : ds == null
            ? 'Coming soon'
            : dsNext!.isEmpty
            ? 'All drawings delivered'
            : '${_itemLabel(dsNext.first)}: ${statusLabel(dsNext.first.status)}',
        () => push(ScheduleScreen(execution: false, leadId: leadId)),
        pill: ds == null
            ? null
            : '${ds.completed} / ${ds.items.length} Delivered',
      ),
      _Binder(
        Icons.pending_actions_outlined,
        'Drawings for Review',
        'Shared sheets awaiting your approval or change requests.',
        !data.drawings.ok
            ? _failed
            : awaiting.isNotEmpty
            ? '${awaiting.first.title} waiting'
            // WIP drawings are never sent to the app, only their count.
            : switch (data.journey.drawingCounts.wip) {
                0 => 'Nothing pending',
                1 => '1 drawing being prepared by your designer',
                final n => '$n drawings being prepared by your designer',
              },
        () => push(const DesignsScreen(initialFilter: 1, showHeading: false), title: 'Drawings for review'),
        pill: awaiting.isEmpty ? null : '${awaiting.length} Awaiting You',
        tone: _Tone.alert,
      ),
      _Binder(
        Icons.task_alt_outlined,
        'Approved Drawings (GFC)',
        'Sheets you have approved — architectural, MEP and fabrication.',
        !data.drawings.ok
            ? _failed
            : finals.isEmpty
            ? 'None approved yet'
            : 'Latest: ${finals.first.title}',
        () => push(const DesignsScreen(initialFilter: 3, showHeading: false), title: 'Approved drawings'),
        pill: finals.isEmpty ? null : '${finals.length} Approved GFC',
      ),
      _Binder(
        Icons.show_chart_rounded,
        'Project Schedule',
        'Execution timeline and key-handover milestone.',
        !data.executionSchedule.ok
            ? _failed
            : es == null && target == null
            ? 'Coming soon'
            : esNext?.isNotEmpty ?? false
            ? 'Next: ${_itemLabel(esNext!.first)}'
            : 'On schedule',
        () => push(
          ScheduleScreen(
            execution: true,
            leadId: leadId,
            targetDate: data.journey.project?.targetDate,
          ),
        ),
        pill: target == null ? null : 'Handover: ${formatDate(target)}',
      ),
    ];
  }

  static DateTime? _instant(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  static String _itemLabel(ScheduleItem i) => [
    if (i.section != null) statusLabel(i.section!),
    if (i.label.isNotEmpty) i.label,
  ].join(' · ');

  /// "Tomorrow 11:30 AM", "Today 4:00 PM", else "2 Nov 11:30 AM".
  static String _when(DateTime at) {
    final now = DateTime.now();
    final days = DateTime(
      at.year,
      at.month,
      at.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    final day = switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => formatDay(at),
    };
    return '$day ${formatTime(at)}';
  }

  @override
  Widget build(BuildContext context) {
    final binders = _binders();
    final active = binders.where((b) => b.pill != null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PROJECT FOLIO',
          style: microStyle(color: _gold).copyWith(fontSize: 10.5),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: Text('Design Workspace', style: display(24))),
            Text(
              active == 0 ? '${binders.length} Binders' : '$active Active Binder${active == 1 ? '' : 's'}',
              style: bodyText(
                12,
                color: ink,
                weight: FontWeight.w600,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, c) {
            // Phones: one column so descriptions stay readable; tablets: two.
            final cols = c.maxWidth >= 600 ? 2 : 1;
            return Column(
              children: [
                for (var r = 0; r < binders.length; r += cols)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: cols == 1
                        ? _BinderCard(binders[r])
                        : IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (var k = r; k < r + cols; k++) ...[
                                  if (k > r) const SizedBox(width: 10),
                                  Expanded(
                                    child: k < binders.length
                                        ? _BinderCard(binders[k])
                                        : const SizedBox(),
                                  ),
                                ],
                              ],
                            ),
                          ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Workspace card; pressing fills the icon tile and tints the title, as in
/// the design's active card.
class _BinderCard extends StatefulWidget {
  final _Binder b;
  const _BinderCard(this.b);
  @override
  State<_BinderCard> createState() => _BinderCardState();
}

class _BinderCardState extends State<_BinderCard> {
  bool _active = false;

  @override
  Widget build(BuildContext context) {
    final b = widget.b;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final (pillBg, pillFg) = _toneColors[b.tone]!;
    final failed = b.footer == _failed;
    return Semantics(
      button: true,
      label: [b.title, ?b.pill, b.footer, b.description].join('. '),
      onTap: b.onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: motion,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: const BorderRadius.all(Radius.circular(4)),
          boxShadow: [
            BoxShadow(
              color: ink.withValues(alpha: _active ? 0.10 : 0.04),
              blurRadius: _active ? 14 : 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: const BorderRadius.all(Radius.circular(4)),
            onHighlightChanged: (v) => setState(() { _active = v; }),
            onTap: b.onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: motion,
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _active ? terraDeep : _panel,
                      borderRadius: const BorderRadius.all(Radius.circular(8)),
                    ),
                    child: Icon(
                      b.icon,
                      size: 20,
                      color: _active ? Colors.white : terraDeep,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: AnimatedDefaultTextStyle(
                                duration: motion,
                                style: bodyText(
                                  15.5,
                                  color: _active ? terraDeep : ink,
                                  weight: FontWeight.w600,
                                ),
                                child: Text(
                                  b.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            if (b.pill != null) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: pillBg,
                                    borderRadius: pillRadius,
                                  ),
                                  child: Text(
                                    b.pill!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: bodyText(
                                      11,
                                      color: pillFg,
                                      weight: FontWeight.w600,
                                      letterSpacing: 0.3,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          b.footer,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: bodyText(
                            13,
                            color: failed ? bad : inkMuted,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  AnimatedSlide(
                    duration: motion,
                    offset: Offset(_active ? 0.25 : 0, 0),
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: terraDeep,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---- palette -------------------------------------------------------------------

class _PalettePanel extends StatelessWidget {
  final List<String> chips;
  final VoidCallback onSpecBoard;
  const _PalettePanel({required this.chips, required this.onSpecBoard});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 16),
    decoration: const BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.all(Radius.circular(4)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.layers_outlined, size: 20, color: _gold),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Approved Palette & Finishes',
                style: bodyText(16.5, color: ink, weight: FontWeight.w500),
              ),
            ),
            TextButton(
              onPressed: onSpecBoard,
              style: TextButton.styleFrom(foregroundColor: terraDeep),
              child: Text(
                'View Spec Board',
                style: bodyText(
                  12.5,
                  color: terraDeep,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in chips)
              Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                decoration: const BoxDecoration(
                  color: _pillNeutral,
                  borderRadius: pillRadius,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: swatchFor(c),
                        shape: BoxShape.circle,
                        border: Border.all(color: line),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        c,
                        overflow: TextOverflow.ellipsis,
                        style: bodyText(
                          13,
                          color: ink,
                          weight: FontWeight.w600,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
