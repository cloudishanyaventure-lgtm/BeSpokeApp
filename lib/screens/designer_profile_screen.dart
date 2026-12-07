import 'package:flutter/material.dart';

import '../api.dart';
import '../market.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/film.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'chat_screen.dart';
import 'consultation_screens.dart';
import 'curated_screens.dart';
import 'designer_search_screen.dart';
import 'discover_screens.dart';
import 'knowledge_screens.dart';
import 'live_connect.dart';
import 'showcase_project_screen.dart';

// ---- shared by the designer-flow screens ---------------------------------------

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];
String clock(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// `Thu 3 Dec, 11:00` — market wall-clock, 24-hour.
String formatSlot(DateTime? d) =>
    d == null ? '' : '${weekdayShort(d)} ${d.day} ${_monthNames[d.month - 1]}, ${clock(d)}';

/// "2026-12" → "December 2026"; anything else is shown as sent.
String formatMonth(String? ym) {
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(ym ?? '');
  if (m == null) return ym ?? '';
  const long = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  final month = int.parse(m[2]!);
  return month < 1 || month > 12 ? ym! : '${long[month - 1]} ${m[1]}';
}

class FlowAvatar extends StatelessWidget {
  final String name;
  final String? url;
  final double radius;
  const FlowAvatar(this.name, this.url, {super.key, this.radius = 22});

  @override
  Widget build(BuildContext context) => url == null
      ? InitialsAvatar(name, radius: radius)
      : ClipOval(child: SizedBox(width: radius * 2, height: radius * 2, child: netImage(url)));
}

/// Pinned action area: one main button on the page (no panel), an optional
/// round button beside it, an optional line under it.
class FlowBar extends StatelessWidget {
  final Widget child;
  final String? note;
  final Widget? alt;
  const FlowBar({super.key, required this.child, this.note, this.alt});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: bg,
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Theme(
            data: Theme.of(context).copyWith(filledButtonTheme: FilledButtonThemeData(style: flowCtaStyle)),
            child: Row(children: [
              Expanded(child: child),
              if (alt != null) ...[const SizedBox(width: 10), alt!],
            ]),
          ),
          if (note != null) ...[
            const SizedBox(height: 7),
            Text(note!, textAlign: TextAlign.center, style: bodyText(12.5, color: inkFaint)),
          ],
        ]),
      ),
    ),
  );
}

final flowCtaStyle = FilledButton.styleFrom(
  backgroundColor: terra,
  foregroundColor: Colors.white,
  disabledBackgroundColor: const Color(0xFFCDBFB6),
  disabledForegroundColor: Colors.white,
  shape: const StadiumBorder(),
  minimumSize: const Size.fromHeight(54),
  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
  textStyle: bodyText(16, weight: FontWeight.w600),
);

/// The main action with an optional second line inside the button
/// ("Book a consultation / Free 30-minute video call").
class FlowCta extends StatelessWidget {
  final String label;
  final String? sub;
  final VoidCallback? onPressed;
  final bool busy;
  const FlowCta({super.key, required this.label, this.sub, this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      onPressed: busy ? null : onPressed,
      style: flowCtaStyle,
      child: busy
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Column(mainAxisSize: MainAxisSize.min, children: [
              Text(label, textAlign: TextAlign.center, style: bodyText(16, color: Colors.white, weight: FontWeight.w600, height: 1.25)),
              if (sub != null)
                Text(
                  sub!,
                  textAlign: TextAlign.center,
                  style: bodyText(12.5, color: Colors.white.withValues(alpha: 0.92), weight: FontWeight.w500, height: 1.25),
                ),
            ]),
    ),
  );
}

/// The round 44 px icon button: white with a soft shadow over photos,
/// a hairline ring on the page.
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color color;
  final bool flat;
  final double size;
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color = ink,
    this.flat = true,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.95),
    shape: CircleBorder(side: flat ? hairline : BorderSide.none),
    elevation: flat ? 0 : 2,
    shadowColor: Colors.black.withValues(alpha: 0.35),
    child: SizedBox.square(
      dimension: size,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        icon: Icon(icon, size: 21, color: color),
      ),
    ),
  );
}

/// Round back (or close) button for the flow screens' app bars.
class FlowBack extends StatelessWidget {
  final bool overImage;
  final bool close;
  const FlowBack({super.key, this.overImage = false, this.close = false});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 10),
    child: Center(
      child: RoundIconButton(
        icon: close ? Icons.close_rounded : Icons.chevron_left_rounded,
        tooltip: close
            ? MaterialLocalizations.of(context).closeButtonTooltip
            : MaterialLocalizations.of(context).backButtonTooltip,
        flat: !overImage,
        onPressed: () => Navigator.maybePop(context),
      ),
    ),
  );
}

/// Round chat button beside the main action; before a designer is chosen
/// questions go to BeSpoke support.
class FlowChatButton extends StatelessWidget {
  final VoidCallback onPressed;
  const FlowChatButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) =>
      RoundIconButton(icon: Icons.chat_bubble_outline_rounded, tooltip: 'Message', size: 54, onPressed: onPressed);
}

/// Small rounded label: "New on BeSpoke", "Call booked", "Shared by studio".
class FlowPill extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  const FlowPill(this.text, {super.key, this.color = terraDeep, this.background = surfaceTint});
  const FlowPill.good(this.text, {super.key}) : color = good, background = goodSoft;
  const FlowPill.warn(this.text, {super.key}) : color = warn, background = warnSoft;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(color: background, borderRadius: pillRadius),
    child: Text(text, style: bodyText(12, color: color, weight: FontWeight.w700, height: 1.3)),
  );
}

/// Dark pill over a photo: "Shared by studio", "▶ 0:15 · CC".
class PhotoBadge extends StatelessWidget {
  final String text;
  final bool play;
  const PhotoBadge(this.text, {super.key, this.play = false});

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(play ? 8 : 10, 4, 10, 4),
    decoration: BoxDecoration(color: const Color(0xB814100E), borderRadius: pillRadius),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (play) ...[const Icon(Icons.play_arrow_rounded, size: 15, color: Colors.white), const SizedBox(width: 3)],
      Text(text, style: bodyText(12.5, color: Colors.white, weight: FontWeight.w600, height: 1.3)),
    ]),
  );
}

/// White card with a hairline: label on the left, value on the right,
/// hairlines between rows (the v6 fact table).
class FactTable extends StatelessWidget {
  final List<(String, String, String?)> rows;
  final double labelWidth;
  const FactTable(this.rows, {super.key, this.labelWidth = 96});

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: EdgeInsets.zero,
    child: Column(children: [
      for (final (i, r) in rows.indexed)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
          child: Row(children: [
            SizedBox(width: labelWidth, child: Text(r.$1, style: bodyText(14, color: inkFaint))),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(r.$2, textAlign: TextAlign.right, style: bodyText(15, color: ink, weight: FontWeight.w600, height: 1.4)),
                if (r.$3 != null) Text(r.$3!, textAlign: TextAlign.right, style: bodyText(12.5, color: inkFaint)),
              ]),
            ),
          ]),
        ),
    ]),
  );
}

/// White card list of check-marked rows with a chevron (protection, checks).
class CheckList extends StatelessWidget {
  final List<(String, String?)> rows;
  final VoidCallback? onTap;
  const CheckList(this.rows, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) => SectionCard(
    padding: EdgeInsets.zero,
    child: Column(children: [
      for (final (i, r) in rows.indexed)
        InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 13, 12, 13),
            decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const CheckDot(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.$1, style: bodyText(15, color: ink, weight: FontWeight.w600, height: 1.35)),
                  if (r.$2 != null) Text(r.$2!, style: bodyText(14.5)),
                ]),
              ),
              if (onTap != null) const Icon(Icons.chevron_right_rounded, size: 20, color: inkFaint),
            ]),
          ),
        ),
    ]),
  );
}

/// Page heading: an optional terracotta kicker, the title, an optional line.
class FlowHeader extends StatelessWidget {
  final String? kicker;
  final String title;
  final String? sub;
  const FlowHeader(this.title, {super.key, this.kicker, this.sub});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    if (kicker != null) ...[Kicker(kicker!), const SizedBox(height: 6)],
    Text(title, style: display(24, height: 1.25)),
    if (sub != null) ...[const SizedBox(height: 6), Text(sub!, style: bodyText(14.5))],
  ]);
}

/// Small uppercase terracotta label above a title or a group.
class Kicker extends StatelessWidget {
  final String text;
  final Color color;
  const Kicker(this.text, {super.key, this.color = terra});

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: bodyText(12, color: color, weight: FontWeight.w700, letterSpacing: 1.4, height: 1.3));
}

/// Two equal outlined buttons side by side ("Add to calendar" / "Reschedule").
class OutlineButtonRow extends StatelessWidget {
  final String a;
  final VoidCallback? onA;
  final String b;
  final VoidCallback? onB;
  final Color bColor;
  const OutlineButtonRow(this.a, this.onA, this.b, this.onB, {super.key, this.bColor = ink});

  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: OutlineButton(label: a, onPressed: onA)),
    const SizedBox(width: 8),
    Expanded(child: OutlineButton(label: b, color: bColor, onPressed: onB)),
  ]);
}

/// White outlined tag ("Victorian homes", "Planning help").
class OutlineTag extends StatelessWidget {
  final String text;
  const OutlineTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(color: surface, borderRadius: pillRadius, border: Border.fromBorderSide(hairline)),
    child: Text(text, style: bodyText(13, color: ink, height: 1.3)),
  );
}

/// Choice chip: ink when on, white with a hairline when off.
class FlowChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const FlowChip(this.label, {super.key, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: selected ? ink : surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? ink : line)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              child: Text(label, style: bodyText(14, color: selected ? Colors.white : ink, weight: FontWeight.w500)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Small green-tinted circle with a check.
class CheckDot extends StatelessWidget {
  final double size;
  const CheckDot({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: goodSoft, shape: BoxShape.circle),
    child: Icon(Icons.check_rounded, size: size * 0.6, color: good),
  );
}

/// Grey placeholder block shown while a section loads.
class Skeleton extends StatelessWidget {
  final double height;
  final double? width;
  const Skeleton({super.key, this.height = 14, this.width});

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: width,
    margin: const EdgeInsets.only(bottom: 10),
    decoration: const BoxDecoration(color: surfaceTint, borderRadius: cardRadius),
  );
}

/// The one-line fit verdict on cards and the profile. Null = say nothing.
({String text, bool good})? fitLine(PublicDesigner d) {
  final fit = d.fit;
  if (fit == null) return null;
  if (fit.fits) {
    return (
      text: fit.likeYours > 0
          ? 'Fits your brief · ${d.firstName} has shared ${fit.likeYours} ${fit.likeYours == 1 ? 'home' : 'homes'} like yours'
          : 'Fits your brief',
      good: true,
    );
  }
  if (fit.partial) return (text: fit.reason ?? 'Only partly matches your brief', good: false);
  return null;
}

/// "Online now" only when the server says so and the designer allows it;
/// otherwise the measured reply time; otherwise nothing.
String? presenceLine(PublicDesigner d) {
  if (d.online) return 'Online now';
  return switch (d.replyHours) {
    null => null,
    24 => 'Usually replies within a day',
    final h => 'Usually replies within $h h',
  };
}

/// Google's rating, always apart from BeSpoke's and labelled as Google's.
class GoogleRatingLine extends StatelessWidget {
  final GoogleRating google;
  const GoogleRatingLine(this.google, {super.key});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: google.url == null ? null : () => openExternal(context, google.url!),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Google ${google.rating.toStringAsFixed(1)} (${google.count})${google.url == null ? '' : ' ›'}',
          style: bodyText(13.5, color: google.url == null ? ink : terraDeep, weight: FontWeight.w600),
        ),
        Text('Shown as Google shows it. Not part of the BeSpoke rating.', style: bodyText(12, color: inkFaint)),
      ]),
    ),
  );
}

/// Rating once there is a reviewed BeSpoke handover; otherwise it says so.
class BespokeRating extends StatelessWidget {
  final PublicDesigner d;
  const BespokeRating(this.d, {super.key});

  @override
  Widget build(BuildContext context) => d.rating == null
      ? const FlowPill('New on BeSpoke')
      : Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, size: 16, color: warn),
          const SizedBox(width: 3),
          Text(
            '${d.rating!.toStringAsFixed(1)} · ${d.ratingCount ?? 0} verified',
            style: bodyText(12.5, color: ink, weight: FontWeight.w600),
          ),
        ]);
}

// ---- profile ------------------------------------------------------------------

/// The designer profile. The card passed in renders at once; the full
/// profile, the shortlist and (when needed) nothing else load behind it.
/// Every section is left out when its data is missing — nothing is invented.
class DesignerProfileScreen extends StatefulWidget {
  final PublicDesigner designer;
  final Future<PublicDesigner> Function(int id)? load;
  final Future<Shortlist?> Function()? loadShortlist;
  const DesignerProfileScreen({super.key, required this.designer, this.load, this.loadShortlist});

  @override
  State<DesignerProfileScreen> createState() => _DesignerProfileScreenState();
}

class _DesignerProfileScreenState extends State<DesignerProfileScreen> {
  late Future<PublicDesigner> _full = _load();
  Shortlist? _shortlist;
  bool _shortlistLoaded = false;
  bool _saving = false;
  String? _room;

  Future<PublicDesigner> _load() => (widget.load ?? Api.designerProfile)(widget.designer.id);

  @override
  void initState() {
    super.initState();
    _loadShortlist();
    briefVersion.addListener(_refresh);
  }

  @override
  void dispose() {
    briefVersion.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() { _full = _load(); });
    _loadShortlist();
  }

  Future<void> _loadShortlist() async {
    Shortlist? list;
    try {
      list = await (widget.loadShortlist ?? Api.shortlist)();
    } catch (_) {}
    if (mounted) setState(() { _shortlist = list; _shortlistLoaded = true; });
  }

  Future<void> _toggleSave(PublicDesigner d) async {
    if (Api.selectedLeadId.value == null) return needsProject(context);
    final list = _shortlist;
    if (list == null || _saving) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _saving = true; });
    try {
      list.has(d.id) ? await Api.unsaveDesigner(d.id) : await Api.saveDesigner(d.id);
      await _loadShortlist();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    } finally {
      if (mounted) setState(() { _saving = false; });
    }
  }

  void _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen)).then((_) {
    if (mounted) _loadShortlist();
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<PublicDesigner>(
    future: _full,
    builder: (context, snap) {
      final d = snap.data ?? widget.designer;
      final loading = snap.connectionState != ConnectionState.done;
      final film = d.page?.film;
      final cover = film?.posterUrl ?? d.page?.coverUrl ?? d.cardPhotoUrl ?? d.portfolioUrls.firstOrNull;
      final saved = _shortlist?.has(d.id) ?? false;
      final over = cover != null;
      // The strip under the hero: more of their work, the last tile says how many more.
      final thumbs = [
        ...d.projects.map((p) => p.cover),
        ...?d.page?.portfolio.map((p) => p.url),
        ...d.portfolioUrls,
      ].nonNulls.where((u) => u.isNotEmpty && u != cover).toSet().toList();
      return Scaffold(
        bottomNavigationBar: _bar(d),
        body: CustomScrollView(slivers: [
          SliverAppBar(
            pinned: true,
            leading: FlowBack(overImage: over),
            leadingWidth: 64,
            actions: [
              if (_shortlist != null && !_shortlist!.decided)
                RoundIconButton(
                  icon: saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: saved ? terra : ink,
                  tooltip: saved ? 'Remove from shortlist' : 'Save to shortlist',
                  flat: !over,
                  onPressed: _saving ? null : () => _toggleSave(d),
                ),
              const SizedBox(width: 8),
              RoundIconButton(
                icon: Icons.ios_share_rounded,
                tooltip: 'Share',
                flat: !over,
                onPressed: () => shareText(context, '${d.name} on BeSpoke: https://bespokedesign.in/designers/${d.id}'),
              ),
              const SizedBox(width: 16),
            ],
            expandedHeight: over ? 300 : null,
            flexibleSpace: over
                ? FlexibleSpaceBar(
                    background: Hero(
                      tag: 'designer-${d.id}',
                      child: film == null ? netImage(cover) : FilmPoster(film, fallbackPoster: cover),
                    ),
                  )
                : null,
          ),
          if (over && thumbs.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.all(4),
              sliver: SliverToBoxAdapter(
                child: Row(children: [
                  for (var i = 0; i < thumbs.length && i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: 4),
                    Expanded(
                      child: GestureDetector(
                              onTap: () => openImage(context, thumbs[i]),
                              child: ClipRRect(
                                borderRadius: const BorderRadius.all(Radius.circular(4)),
                                child: SizedBox(
                                  height: 76,
                                  child: Stack(fit: StackFit.expand, children: [
                                    netImage(thumbs[i]),
                                    if (i == 2 && thumbs.length > 3)
                                      ColoredBox(
                                        color: const Color(0x8014100E),
                                        child: Center(
                                          child: Text('+${thumbs.length - 3}',
                                              style: bodyText(15, color: Colors.white, weight: FontWeight.w600)),
                                        ),
                                      ),
                                  ]),
                                ),
                              ),
                            ),
                    ),
                  ],
                ]),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            sliver: SliverList.list(children: [
              _who(d),
              if (snap.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: _RetryBanner(
                    "Couldn't load the full profile.",
                    onRetry: () => setState(() { _full = _load(); }),
                  ),
                ),
              if (loading) ...const [
                SizedBox(height: 24),
                Skeleton(height: 18, width: 180),
                Skeleton(height: 90),
                Skeleton(height: 18, width: 140),
                Skeleton(height: 140),
              ] else ...[
                _trust(d),
                _fitCard(d),
                _pricing(d),
                _homes(d),
                _designs(d),
                _process(),
                _reviews(d),
                _protection(),
                _brands(d),
              ],
            ]),
          ),
        ]),
      );
    },
  );

  // ---- who ----

  Widget _who(PublicDesigner d) {
    final verdict = fitLine(d);
    final noBrief = d.fit != null && !d.fit!.fits && !d.fit!.partial;
    final verified = d.checks.where((c) => c.verified).map((c) => c.label).toList();
    final role = Text.rich(
      TextSpan(children: [
        if (d.title != null) TextSpan(text: '${d.title} · '),
        if (d.companyName != null)
          TextSpan(
            text: d.companyName,
            style: d.companySlug == null
                ? null
                : bodyText(14, color: terraDeep, weight: FontWeight.w600).copyWith(
                    decoration: TextDecoration.underline,
                    decorationColor: const Color(0xFFD9B29E),
                  ),
          ),
        if (d.city != null) TextSpan(text: '${d.companyName == null ? '' : ' · '}${d.city}'),
      ]),
      style: bodyText(14),
    );
    final presence = presenceLine(d);
    // Same test as the hero: no photo at the top means the portrait leads.
    final noPhoto = (d.page?.film?.posterUrl ?? d.page?.coverUrl ?? d.cardPhotoUrl ?? d.portfolioUrls.firstOrNull) == null;
    final avatar = DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: bg, spreadRadius: 3), BoxShadow(color: line, spreadRadius: 4)],
      ),
      child: FlowAvatar(d.name, d.avatarUrl, radius: noPhoto ? 72 : 48),
    );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (noPhoto && d.rating == null) ...[const _NewPill(), const SizedBox(height: 8)],
      Text(d.name, style: display(27, height: 1.15)),
      const SizedBox(height: 3),
      InkWell(
        onTap: d.companySlug == null ? null : () => openStudio(context, d.companySlug!),
        child: role,
      ),
      if (presence != null) ...[
        const SizedBox(height: 4),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: d.online ? const Color(0xFF2E9E5B) : const Color(0xFFB9AFA7),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(presence,
                style: bodyText(13, color: d.online ? good : inkFaint, weight: d.online ? FontWeight.w600 : FontWeight.w500)),
          ),
        ]),
      ],
    ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // No photo of their work: the portrait leads, larger, above the name.
      if (noPhoto) ...[avatar, const SizedBox(height: 14), text]
      else Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        avatar,
        const SizedBox(width: 14),
        Expanded(child: Padding(padding: const EdgeInsets.only(top: 6), child: text)),
      ]),
      if (verdict != null) ...[
        const SizedBox(height: 14),
        _Hook(
          verdict.good ? verdict.text : '${verdict.text} See who fits',
          tone: verdict.good ? _HookTone.good : _HookTone.mid,
          onTap: verdict.good ? null : () => _push(const DesignerSearchScreen()),
        ),
      ] else if (noBrief) ...[
        const SizedBox(height: 14),
        _Hook(
          'Tell us about your home (2 min) to see if ${d.firstName} fits',
          tone: _HookTone.none,
          onTap: () => Api.selectedLeadId.value == null ? needsProject(context) : openBriefWizard(context),
        ),
      ],
      if (d.page?.quote != null)
        Container(
          margin: const EdgeInsets.only(top: 14),
          padding: const EdgeInsets.only(left: 14),
          decoration: const BoxDecoration(border: Border(left: BorderSide(color: sand, width: 3))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('“${d.page!.quote}”', style: display(16, weight: FontWeight.w500, style: FontStyle.italic, height: 1.5)),
            const SizedBox(height: 4),
            Text(d.name, style: bodyText(13, color: inkFaint)),
          ]),
        )
      else if (d.bio?.isNotEmpty ?? false) ...[
        const SizedBox(height: 14),
        Text(d.bio!, style: bodyText(14.5, color: ink)),
      ],
      if (d.checks.isNotEmpty) ...[
        const SizedBox(height: 14),
        SectionCard(
          onTap: () => _push(DesignerChecksScreen(designer: d)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(children: [
            verified.isEmpty
                ? const Icon(Icons.hourglass_top_rounded, size: 20, color: warn)
                : const CheckDot(size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                verified.isEmpty
                    ? const TextSpan(text: 'Checks in progress')
                    : TextSpan(children: [
                        const TextSpan(text: 'Checked by BeSpoke: ', style: TextStyle(fontWeight: FontWeight.w600)),
                        TextSpan(text: verified.length > 2 ? '${verified.length} checks' : verified.join(', ')),
                      ]),
                style: bodyText(14, color: ink),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 20, color: inkFaint),
          ]),
        ),
      ],
    ]);
  }

  /// Three honest cells: rating or "none yet", self-reported years, homes
  /// with their source.
  Widget _trust(PublicDesigner d) {
    // (big, small, big is a number in serif)
    final cells = <(String, String, bool)>[
      d.rating == null
          ? ('No BeSpoke reviews yet', 'New on BeSpoke', false)
          : ('★ ${d.rating!.toStringAsFixed(1)}', '${d.ratingCount ?? 0} verified reviews', true),
      if (d.yearsExperience != null) ('${d.yearsExperience}', 'years · self-reported', true),
      if (d.homesOnPlatform > 0)
        ('${d.homesOnPlatform}', 'homes on BeSpoke', true)
      else if (d.sharedHomes > 0)
        ('${d.sharedHomes}', 'homes shared by studio', true),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SectionCard(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, c) in cells.indexed) ...[
              if (i > 0) const VerticalDivider(width: 1, color: line),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(
                      c.$1,
                      textAlign: TextAlign.center,
                      style: c.$3 ? display(17, weight: FontWeight.w700, height: 1.3) : bodyText(13, color: ink, weight: FontWeight.w700, height: 1.35),
                    ),
                    Text(c.$2, textAlign: TextAlign.center, style: bodyText(12, color: inkFaint, height: 1.3)),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  // ---- right for your home? ----

  Widget _fitCard(PublicDesigner d) {
    final p = d.page;
    final timeline = p?.timelineMinDays == null
        ? null
        : p!.timelineMaxDays == null || p.timelineMaxDays == p.timelineMinDays
        ? '${p.timelineMinDays} days'
        : '${p.timelineMinDays}–${p.timelineMaxDays} days';
    final rows = <(String, String, String?)>[
      if (p?.homeTypes.isNotEmpty ?? false) ('Projects', p!.homeTypes.join(' · '), null),
      if (p?.serviceAreas.isNotEmpty ?? false) ('Works in', p!.serviceAreas.join(', '), null),
      if (d.priceMin != null || d.priceMax != null)
        ('Homes delivered', market.range(d.priceMin, d.priceMax), '${d.homesOnPlatform} on BeSpoke'),
      if (timeline != null) ('Timeline', timeline, null),
      if (p?.availableFrom != null) ('Can start', formatMonth(p!.availableFrom), null),
      if (p?.languages.isNotEmpty ?? false) ('Speaks', p!.languages.join(', '), null),
    ];
    // Styles and services are the designer's specialities (the v6 tags).
    final tags = {...d.styles, ...?p?.services}.toList();
    if (rows.isEmpty && tags.isEmpty) return const SizedBox.shrink();
    return _Section('Right for your home?', children: [
      if (rows.isNotEmpty) FactTable(rows),
      if (tags.isNotEmpty) ...[
        const SizedBox(height: 12),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tags) OutlineTag(t)]),
      ],
    ]);
  }

  // ---- pricing ----

  Widget _pricing(PublicDesigner d) {
    final m = market;
    final fees = d.page?.fees ?? const <DesignerFee>[];
    final cards = m.platformPackages
        ? [
            for (final p in m.packages)
              (
                p.name,
                p.from.isEmpty ? null : 'from ${m.moneyShort(p.from.values.reduce((a, b) => a < b ? a : b))}',
                p.includes,
              ),
          ]
        : [for (final f in fees) (f.name, f.price == null ? f.label : m.moneyShort(f.price!), f.description)];
    if (cards.isEmpty) return const SizedBox.shrink();
    return _Section(m.platformPackages ? 'BeSpoke packages' : '${d.firstName}’s fees', children: [
      if (m.pricingNote != null)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(m.pricingNote!, style: bodyText(13))),
      for (final c in cards)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SectionCard(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(c.$1, style: display(17, height: 1.3))),
                if (c.$2 != null) ...[
                  const SizedBox(width: 10),
                  // "from ₹4,800": the word small and faint, the money in serif.
                  Builder(builder: (_) {
                    final price = c.$2!;
                    final cut = price.startsWith('from ') ? 5 : 0;
                    return Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      if (cut > 0) Text('from', style: bodyText(13, color: inkFaint, height: 1.3)),
                      Text(price.substring(cut), style: display(18, weight: FontWeight.w700, height: 1.3)),
                    ]);
                  }),
                ],
              ]),
              if (c.$3 != null) ...[const SizedBox(height: 6), Text(c.$3!, style: bodyText(14))],
            ]),
          ),
        ),
      if (m.platformPackages && m.packages.any((p) => p.from.length > 1))
        _Link('What’s included, by home type', onTap: () => _showIncluded(context)),
      if (m.taxLine.isNotEmpty) Text(m.taxLine, style: bodyText(13, color: inkFaint)),
    ]);
  }

  // ---- homes ----

  Widget _homes(PublicDesigner d) {
    final rooms = {for (final p in d.projects) ...p.rooms}.toList();
    final shown = _room == null ? d.projects : d.projects.where((p) => p.rooms.contains(_room)).toList();
    final photos = d.page?.portfolio.where((p) => p.url.isNotEmpty).toList() ?? const <ShowcasePhoto>[];
    final loose = photos.isNotEmpty ? photos.map((p) => p.url).toList() : d.portfolioUrls;
    return _Section('Recent homes', children: [
      if (d.projects.isEmpty && loose.isEmpty)
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('No projects shared yet', style: bodyText(14.5, color: ink, weight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('${d.firstName} is adding past work. Until then, ask about it in a free call.', style: bodyText(13.5)),
          ]),
        ),
      if (rooms.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(children: [
              FlowChip('All', selected: _room == null, onTap: () => setState(() { _room = null; })),
              for (final r in rooms) ...[
                const SizedBox(width: 8),
                FlowChip(r, selected: _room == r, onTap: () => setState(() { _room = r; })),
              ],
            ]),
          ),
        ),
      for (final p in shown) _ProjectCard(p, onTap: () => _push(ShowcaseProjectScreen(project: p, designer: d))),
      if (shown.any((p) => !p.onPlatform)) ...[
        const SizedBox(height: 10),
        Text('Shared by the studio. Not checked by BeSpoke.', style: bodyText(13, color: inkFaint)),
      ],
      if (d.projects.isEmpty && loose.isNotEmpty) ...[
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          children: [
            for (final url in loose)
              Semantics(
                button: true,
                label: 'Portfolio image',
                child: GestureDetector(
                  onTap: () => openImage(context, url),
                  child: ClipRRect(borderRadius: cardRadius, child: netImage(url)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text('Photos shared by the studio. Not checked by BeSpoke.', style: bodyText(12, color: inkFaint)),
      ],
    ]);
  }

  Widget _designs(PublicDesigner d) => d.companySlug == null
      ? const SizedBox.shrink()
      : Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: terraDeep, padding: EdgeInsets.zero),
            onPressed: () => _push(CuratedSpacesScreen(studio: d.companySlug)),
            icon: const Icon(Icons.auto_awesome_outlined, size: 18),
            label: const Text('3D designs from this studio'),
          ),
        );

  // ---- process, reviews, protection, brands ----

  Widget _process() {
    final steps = market.steps;
    if (steps.isEmpty) return const SizedBox.shrink();
    return _Section('How it works', children: [
      for (final (i, s) in steps.indexed)
        Container(
          decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
          child: _Numbered(i + 1, s.$1, s.$2),
        ),
    ]);
  }

  Widget _reviews(PublicDesigner d) => _Section('What homeowners say', children: [
    if (d.rating == null)
      SectionCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('No BeSpoke reviews yet', style: bodyText(15.5, color: ink, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Reviews appear after a BeSpoke project is handed over. Only those homeowners can review.',
            style: bodyText(14),
          ),
        ]),
      )
    else
      SectionCard(
        onTap: () => _push(DesignerReviewsScreen(designer: d)),
        child: Row(children: [
          const Icon(Icons.star_rounded, color: warn, size: 22),
          const SizedBox(width: 6),
          Text(d.rating!.toStringAsFixed(1), style: display(20)),
          const SizedBox(width: 10),
          Expanded(child: Text('${d.ratingCount ?? 0} verified reviews', style: bodyText(13.5))),
          Text('See all ›', style: bodyText(13.5, color: terraDeep, weight: FontWeight.w600)),
        ]),
      ),
    if (d.google != null) ...[const SizedBox(height: 10), GoogleRatingLine(d.google!)],
  ]);

  Widget _protection() {
    final rows = market.protection;
    if (rows.isEmpty) return const SizedBox.shrink();
    return _Section('How you’re protected', children: [
      CheckList([for (final r in rows) (r.$1, r.$2)]),
    ]);
  }

  Widget _brands(PublicDesigner d) {
    final brands = d.page?.brands ?? const <String>[];
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text((brands.isEmpty ? 'Materials and brands' : 'Brands ${d.firstName} trusts').toUpperCase(),
            style: bodyText(12, color: terra, weight: FontWeight.w700, letterSpacing: 1.4)),
        const SizedBox(height: 6),
        for (final b in brands)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(b, style: bodyText(15, color: ink, weight: FontWeight.w600)),
              if (d.page?.brandNotes[b] case final note?)
                Text('“$note”', style: bodyText(13.5, style: FontStyle.italic)),
            ]),
          ),
        _Link(brands.isEmpty ? 'Preferred brands · Knowledge Centre' : 'Why these brands · Knowledge Centre',
            onTap: () => _push(const KnowledgeCentreScreen())),
      ]),
    );
  }

  // ---- bottom bar ----

  /// One action, chosen by where this customer and this designer stand.
  Widget? _bar(PublicDesigner d) {
    if (!_shortlistLoaded) return null;
    final list = _shortlist;
    if (Api.selectedLeadId.value == null) {
      return FlowBar(
        note: 'A 2-minute brief tells the designer what you need.',
        child: PrimaryButton(label: 'Start 2-min brief', onPressed: () => needsProject(context)),
      );
    }
    // Server without the shortlist flow: today's direct Connect.
    if (list == null) {
      return FlowBar(
        child: PrimaryButton(
          label: 'Connect with ${d.firstName}',
          onPressed: () => connectWithDesigner(context, d),
        ),
      );
    }
    if (list.decided) {
      final mine = list.assignedDesignerId == d.id ||
          (list.assignedStudioSlug != null && list.assignedStudioSlug == d.companySlug);
      // With another studio: no action — a project has one studio.
      if (!mine) return null;
      return FlowBar(
        child: PrimaryButton(
          label: 'Message your designer',
          icon: Icons.chat_bubble_outline_rounded,
          onPressed: () => _push(const ChatScreen()),
        ),
      );
    }
    final booking = list.of(d.id)?.consultation;
    if (booking != null && (booking.active || booking.done)) {
      return FlowBar(
        note: booking.requested ? 'Waiting for ${d.firstName} to confirm' : null,
        child: PrimaryButton(
          label: booking.done ? 'See ${d.firstName}’s summary' : 'View your booking',
          onPressed: () => _push(BookingStatusScreen(consultation: booking)),
        ),
      );
    }
    if (d.page?.acceptingProjects == false) {
      return FlowBar(
        note: '${d.firstName} is fully booked right now.',
        child: PrimaryButton(label: 'See other designers', onPressed: () => _push(const DesignerSearchScreen())),
      );
    }
    final format = market.formats.firstOrNull;
    return FlowBar(
      alt: FlowChatButton(onPressed: () => openSupport(context)),
      child: FlowCta(
        label: 'Book a consultation',
        sub: format == null ? null : 'Free ${format.minutes}-minute ${format.label.toLowerCase()}',
        onPressed: () => _push(BookConsultationScreen(designer: d)),
      ),
    );
  }
}

/// Package prices for every home type (the "what's included" sheet).
void _showIncluded(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) {
    final m = market;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text('What’s included, by home type', style: display(19)),
          const SizedBox(height: 14),
          for (final p in m.packages) ...[
            Text(p.name, style: display(16)),
            if (p.includes != null) Text(p.includes!, style: bodyText(13.5)),
            const SizedBox(height: 6),
            _KeyValues([for (final e in p.from.entries) (e.key, 'from ${m.moneyShort(e.value)}')]),
            const SizedBox(height: 14),
          ],
          if (m.taxLine.isNotEmpty) Text(m.taxLine, style: bodyText(12, color: inkFaint)),
        ]),
      ),
    );
  },
);

enum _HookTone { good, mid, none }

/// The fit verdict under the name: green fits, amber partly, tinted no brief.
class _Hook extends StatelessWidget {
  final String text;
  final _HookTone tone;
  final VoidCallback? onTap;
  const _Hook(this.text, {required this.tone, this.onTap});

  @override
  Widget build(BuildContext context) {
    final (bgColor, fg, dot, icon) = switch (tone) {
      _HookTone.good => (goodSoft, good, good, Icons.check_rounded),
      _HookTone.mid => (warnSoft, const Color(0xFF7A4E0E), warn, Icons.priority_high_rounded),
      _HookTone.none => (surfaceTint, ink, terra, Icons.arrow_forward_rounded),
    };
    return InkWell(
      onTap: onTap,
      borderRadius: cardRadius,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(color: bgColor, borderRadius: cardRadius),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 20,
            height: 20,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            child: Icon(icon, size: 13, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: bodyText(14.5, color: fg, weight: FontWeight.w600, height: 1.4))),
          if (onTap != null) Icon(Icons.chevron_right_rounded, size: 20, color: fg),
        ]),
      ),
    );
  }
}

/// "● New on BeSpoke" over a profile with no rating yet.
class _NewPill extends StatelessWidget {
  const _NewPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
    decoration: const BoxDecoration(color: surfaceTint, borderRadius: pillRadius),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 6, height: 6, decoration: const BoxDecoration(color: terra, shape: BoxShape.circle)),
      const SizedBox(width: 6),
      Text('New on BeSpoke', style: bodyText(13, color: terraDeep, weight: FontWeight.w600, height: 1.3)),
    ]),
  );
}

class _RetryBanner extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const _RetryBanner(this.text, {required this.onRetry});

  @override
  Widget build(BuildContext context) => SectionCard(
    background: warnSoft,
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    child: Row(children: [
      Expanded(child: Text(text, style: bodyText(13.5, color: ink))),
      TextButton(onPressed: onRetry, child: const Text('Retry')),
    ]),
  );
}

class _Section extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Section(this.title, {required this.children});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: display(22, height: 1.25)),
      const SizedBox(height: 12),
      ...children,
    ]),
  );
}

/// Label/value rows with hairlines between them.
class _KeyValues extends StatelessWidget {
  final List<(String, String)> rows;
  const _KeyValues(this.rows);

  @override
  Widget build(BuildContext context) => Column(children: [
    for (final (i, r) in rows.indexed)
      Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 112, child: Text(r.$1, style: bodyText(13))),
          Expanded(child: Text(r.$2, style: bodyText(13.5, color: ink, weight: FontWeight.w600))),
        ]),
      ),
  ]);
}

class _Numbered extends StatelessWidget {
  final int number;
  final String title;
  final String body;
  const _Numbered(this.number, this.title, this.body);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(children: [
      NumberDot(number),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: bodyText(15, color: ink, weight: FontWeight.w500, height: 1.35)),
          if (body.isNotEmpty) Text(body, style: bodyText(13, color: inkFaint)),
        ]),
      ),
    ]),
  );
}

/// Tinted circle with a step number.
class NumberDot extends StatelessWidget {
  final int number;
  final double size;
  const NumberDot(this.number, {super.key, this.size = 30});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: surfaceTint, shape: BoxShape.circle),
    child: Text('$number', style: bodyText(13, color: terraDeep, weight: FontWeight.w700, height: 1)),
  );
}

/// "What's included ›": a 44 px tall text link in the deep terracotta.
class _Link extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _Link(this.text, {required this.onTap});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Align(
        alignment: Alignment.centerLeft,
        widthFactor: 1,
        child: Text('$text ›', style: bodyText(15, color: terraDeep, weight: FontWeight.w600)),
      ),
    ),
  );
}

class _ProjectCard extends StatelessWidget {
  final ShowcaseProject p;
  final VoidCallback onTap;
  const _ProjectCard(this.p, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cost = market.range(p.costMin, p.costMax);
    final meta = [
      p.homeType,
      if (cost.isNotEmpty) cost,
      if (p.durationDays != null) '${p.durationDays} days',
      p.society ?? p.locality,
    ].whereType<String>().join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: InkWell(
        onTap: onTap,
        borderRadius: cardRadius,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(
            borderRadius: cardRadius,
            child: SizedBox(
              height: 200,
              width: double.infinity,
              child: Stack(fit: StackFit.expand, children: [
                netImage(p.cover),
                if (p.photos.map((x) => x.film).nonNulls.firstOrNull case final film?)
                  Positioned(left: 10, top: 10, child: PhotoBadge(film.badge.isEmpty ? 'Film' : film.badge, play: true)),
                if (!p.onPlatform) const Positioned(left: 10, bottom: 10, child: PhotoBadge('Shared by studio')),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          Text(p.title, style: display(17, height: 1.3)),
          if (meta.isNotEmpty) ...[const SizedBox(height: 2), Text(meta, style: bodyText(13.5, color: inkFaint))],
        ]),
      ),
    );
  }
}

// ---- checks -------------------------------------------------------------------

/// "Checks on {designer}": what BeSpoke has verified, and — kept apart —
/// what the studio has only declared so far.
class DesignerChecksScreen extends StatelessWidget {
  final PublicDesigner designer;
  const DesignerChecksScreen({super.key, required this.designer});

  @override
  Widget build(BuildContext context) {
    final done = designer.checks.where((c) => c.verified).toList();
    final pending = designer.checks.where((c) => !c.verified).toList();
    Widget group(String label, List<DesignerCheck> checks) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 18),
        Kicker(label, color: inkMuted),
        const SizedBox(height: 8),
        SectionCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final (i, c) in checks.indexed)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
                decoration: BoxDecoration(border: i == 0 ? null : const Border(top: hairline)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.label, style: bodyText(15, color: ink, weight: FontWeight.w600, height: 1.35)),
                      if (c.detail != null && !c.detail!.toLowerCase().contains(c.pendingLabel.toLowerCase()))
                        Text(c.detail!, style: bodyText(13.5)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  c.verified ? const FlowPill.good('✓ Current') : FlowPill(c.pendingLabel),
                ]),
              ),
          ]),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(leading: const FlowBack(), leadingWidth: 64),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
        FlowHeader('Checks on ${designer.firstName}', kicker: 'Checked by BeSpoke'),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(color: surfaceTint, borderRadius: cardRadius),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: pending.isEmpty ? good : terraDeep, shape: BoxShape.circle),
              child: Icon(pending.isEmpty ? Icons.check_rounded : Icons.more_horiz_rounded, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                [
                  '${done.length} ${done.length == 1 ? 'check' : 'checks'} done',
                  if (pending.isNotEmpty) '${pending.length} not checked yet',
                ].join(' · '),
                style: display(18, height: 1.35),
              ),
            ),
          ]),
        ),
        if (done.isNotEmpty) group('Checked by BeSpoke', done),
        if (pending.isNotEmpty) group('Declared by the studio, not checked yet', pending),
        if (market.legalLine != null) ...[
          const SizedBox(height: 12),
          Text(market.legalLine!, style: bodyText(13, color: inkFaint)),
        ],
      ]),
    );
  }
}

// ---- reviews ------------------------------------------------------------------

class DesignerReviewsScreen extends StatefulWidget {
  final PublicDesigner designer;
  final Future<List<PublicReview>> Function(int id)? load;
  const DesignerReviewsScreen({super.key, required this.designer, this.load});

  @override
  State<DesignerReviewsScreen> createState() => _DesignerReviewsScreenState();
}

class _DesignerReviewsScreenState extends State<DesignerReviewsScreen> {
  late Future<List<PublicReview>> _future = _load();
  Future<List<PublicReview>> _load() => (widget.load ?? Api.designerReviews)(widget.designer.id);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(leading: const FlowBack(), leadingWidth: 64),
    body: FutureBuilder<List<PublicReview>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) {
          return ErrorView(userMessage(snap.error), onRetry: () => setState(() { _future = _load(); }));
        }
        final list = snap.data!;
        return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
          FlowHeader('Reviews of ${widget.designer.firstName}'),
          const SizedBox(height: 14),
          if (list.isEmpty)
            SectionCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('No BeSpoke reviews yet', style: bodyText(15.5, color: ink, weight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('Reviews appear after a BeSpoke project is handed over. Only those homeowners can review.',
                    style: bodyText(14)),
              ]),
            ),
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Semantics(
                    label: '${r.stars} out of 5 stars',
                    child: ExcludeSemantics(
                      child: Row(children: [
                        for (var i = 0; i < 5; i++)
                          Icon(Icons.star_rounded, size: 17, color: i < r.stars ? warn : line),
                      ]),
                    ),
                  ),
                  if (r.comment != null) ...[
                    const SizedBox(height: 6),
                    Text(r.comment!, style: bodyText(14, color: ink)),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    ['✓ Verified', r.author, r.homeType, r.city, formatDate(r.at)]
                        .whereType<String>()
                        .where((s) => s.isNotEmpty)
                        .join(' · '),
                    style: bodyText(12, color: inkFaint),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Only homeowners with a finished BeSpoke project can leave a review, and only with their consent to publish.',
            style: bodyText(13, color: inkFaint),
          ),
          if (widget.designer.google case final g?) ...[
            const SizedBox(height: 18),
            SectionCard(
              onTap: g.url == null ? null : () => openExternal(context, g.url!),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('Google reviews', style: bodyText(15, color: ink, weight: FontWeight.w600))),
                  Text('★ ${g.rating.toStringAsFixed(1)} · ${g.count}', style: bodyText(15, color: ink)),
                ]),
                const SizedBox(height: 6),
                Text('Shown as Google shows them. Not part of the BeSpoke rating.', style: bodyText(13, color: inkFaint)),
              ]),
            ),
          ],
        ]);
      },
    ),
  );
}
