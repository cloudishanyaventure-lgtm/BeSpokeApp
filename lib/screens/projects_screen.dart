import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_screen.dart';
import 'brief_wizard_screen.dart';
import 'proposals_screen.dart';

/// My Projects — the project-tracking half of the old home tab: brief nudge,
/// the design journey timeline, and the door into the brief / scope document.

// ---- journey copy (mirrors frontend/lib/domain.ts so web and app agree) -----

const _stages = [
  'NEW_INQUIRY',
  'CONTACTED',
  'SITE_VISIT',
  'PROPOSAL_SENT',
  'NEGOTIATION',
  'WON',
];

const _stageLabel = {
  'NEW_INQUIRY': 'Request received',
  'CONTACTED': 'Designer reached out',
  'SITE_VISIT': 'Site visit',
  'PROPOSAL_SENT': 'Proposal shared',
  'NEGOTIATION': 'Finalising scope',
  'WON': 'Project confirmed',
  'LOST': 'Closed',
};

const _stageDesc = {
  'NEW_INQUIRY': "We've received your request and are matching you with the right designer.",
  'CONTACTED': 'Your designer is getting to know your brief and lining up next steps.',
  'SITE_VISIT': 'We measure, photograph and understand your space in person.',
  'PROPOSAL_SENT': "A detailed proposal is with you — review it whenever you're ready.",
  'NEGOTIATION': 'We refine scope and numbers together until it feels right.',
  'WON': 'Your project is confirmed — the studio is mobilising.',
  'LOST': 'This enquiry is closed — message us any time to pick it back up.',
};

String _openingDesc(Journey j) {
  final studio = j.company?.name;
  if (j.designer != null) {
    return '${j.designer!.name} is your designer and will be in touch shortly.';
  }
  if (j.transferState == 'ACCEPTED') {
    return '${studio ?? 'Your studio'} has your brief and is assigning a designer.';
  }
  if (j.transferState == 'TRANSFERRED') {
    return "We've matched you with ${studio ?? 'a studio'} — waiting for them to confirm.";
  }
  return _stageDesc['NEW_INQUIRY']!;
}

/// The brief fields the ring counts — only what the customer wizard collects
/// (style/budget questions are staff-filled now). Rooms count as one more.
const _briefKeys = [
  'spaceType',
  'scopeOfWork',
  'totalAreaSqft',
  'occupancyStatus',
  'renovationReason',
  'wfhMembers',
  'guestFrequency',
  'petsKids',
  'totalAdults',
  'seniorCitizens',
  'kidsDetails',
];

int briefPercent(RequirementForm? form) {
  if (form == null) return 0;
  var filled = form.rooms.isEmpty ? 0 : 1;
  for (final key in _briefKeys) {
    final value = form.raw[key];
    if (value == null) continue;
    if (value is String && value.trim().isEmpty) continue;
    filled++;
  }
  return (filled * 100 / (_briefKeys.length + 1)).round();
}

typedef _ProjectsData = ({Journey journey, RequirementForm? form, bool active});

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key});

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  late Future<_ProjectsData> _future = _load();

  @override
  void initState() {
    super.initState();
    // The brief may be completed from a different tab (Explore's nudge, the
    // standalone brief screen) while this one stays alive off-screen —
    // refetch on every save so this doesn't linger showing 0% complete.
    briefVersion.addListener(_refresh);
  }

  @override
  void dispose() {
    briefVersion.removeListener(_refresh);
    super.dispose();
  }

  Future<_ProjectsData> _load() async {
    final results = await Future.wait(
        [Api.journey(), Api.requirementForm(), Api.invoices(), Api.drawings()]);
    final invoices = results[2] as List<Invoice>;
    final drawings = results[3] as List<Drawing>;
    return (
      journey: results[0] as Journey,
      form: results[1] as RequirementForm?,
      // Active project = payment received OR design started — the same rule
      // the backend uses for the website's active-project counts.
      active: invoices.any((i) => i.payments.isNotEmpty) || drawings.isNotEmpty,
    );
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() { _future = future; });
    try {
      await future;
    } catch (_) {
      // The FutureBuilder renders the failure; this just stops the spinner.
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_ProjectsData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const LoadingView(message: 'Loading your project');
        }
        if (snap.hasError || !snap.hasData) {
          return ErrorView(
            snap.error?.toString() ?? "Couldn't load your project",
            onRetry: _refresh,
          );
        }
        final journey = snap.data!.journey;
        final needsBrief = !journey.hasForm || journey.formStatus == 'DRAFT';

        return RefreshIndicator(
          onRefresh: _refresh,
          color: terra,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
            children: [
              Text('My projects', style: display(26)),
              const SizedBox(height: 18),
              if (journey.pendingQuoteCount > 0) ...[
                _ProposalBanner(count: journey.pendingQuoteCount),
                const SizedBox(height: 16),
              ],
              if (needsBrief) ...[
                _BriefCard(percent: briefPercent(snap.data!.form)),
                const SizedBox(height: 16),
              ],
              if (snap.data!.active)
                SectionCard(
                  title: 'Your design journey',
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                  child: JourneyTimelineView(journey: journey),
                )
              else
                SectionCard(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No active projects yet', style: display(15.5)),
                      const SizedBox(height: 6),
                      Text(
                        'Your project appears here once a payment is received '
                        'or design work begins. Track your request in Profile → '
                        'Your design journey.',
                        style: bodyText(13.5),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              SectionCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const BriefScreen())),
                child: Row(
                  children: [
                    const Icon(Icons.assignment_outlined, size: 20, color: terra),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('My brief & project scope', style: display(15.5)),
                          const SizedBox(height: 4),
                          Text('Everything you told us, in one document.',
                              style: bodyText(13)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, size: 20, color: inkFaint),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---- proposal banner --------------------------------------------------------

class _ProposalBanner extends StatelessWidget {
  final int count;
  const _ProposalBanner({required this.count});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      tinted: true,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ProposalsScreen())),
      child: Row(
        children: [
          Container(
            height: 38,
            width: 38,
            decoration: const BoxDecoration(color: surface, shape: BoxShape.circle),
            child: const Icon(Icons.description_outlined, size: 19, color: terra),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              count == 1
                  ? '1 proposal awaiting your review'
                  : '$count proposals awaiting your review',
              style: bodyText(14.5, color: ink, weight: FontWeight.w600),
            ),
          ),
          const Icon(Icons.arrow_forward_rounded, size: 18, color: terra),
        ],
      ),
    );
  }
}

// ---- journey timeline -------------------------------------------------------

class JourneyStep {
  final String label;
  final String description;
  final DateTime? at;

  /// Whether this step has actually happened. Routing and the sales pipeline
  /// advance independently, so reachability is per step, not a single cursor.
  final bool reached;
  const JourneyStep(this.label, this.description, this.at, {required this.reached});
}

/// Route steps first, then the lead pipeline — one timeline, because the phone
/// has no room for two (MOBILE_APP.md §3d). Returns the steps and the index of
/// the current one: the last step actually reached. A studio can accept before
/// anyone moves the sales stage on, so the two halves are read independently.
(List<JourneyStep>, int) journeyTimeline(Journey journey) {
  final studio = journey.company?.name;
  final route = {for (final e in journey.routeHistory) e.state: e};
  final lead = journey.lead;
  final status = lead?.status ?? 'NEW_INQUIRY';
  final stageIdx = _stages.indexOf(status);
  final history = {
    for (final e in lead?.stageHistory ?? const <StageEvent>[]) e.stage: e.at,
  };

  final steps = <JourneyStep>[
    // Chronology: the request exists before any studio matching can happen.
    JourneyStep(
      _stageLabel['NEW_INQUIRY']!,
      _openingDesc(journey),
      history['NEW_INQUIRY'] ?? lead?.createdAt,
      reached: true,
    ),
    JourneyStep(
      'With BeSpoke',
      "Your request is in — we're matching you with the right studio.",
      route['POOL']?.at ?? lead?.createdAt,
      reached: route.containsKey('POOL'),
    ),
    JourneyStep(
      studio == null ? 'Matched with a studio' : 'Matched with $studio',
      'Your brief is with ${studio ?? 'the studio'} — waiting for them to confirm.',
      route['TRANSFERRED']?.at,
      reached: route.containsKey('TRANSFERRED'),
    ),
    JourneyStep(
      'Studio accepted',
      '${studio ?? 'The studio'} has taken your project on.',
      route['ACCEPTED']?.at,
      reached: route.containsKey('ACCEPTED'),
    ),
  ];

  // NEW_INQUIRY already emitted above, so start from the second stage.
  for (var i = 1; i < _stages.length; i++) {
    final stage = _stages[i];
    steps.add(JourneyStep(
      _stageLabel[stage]!,
      _stageDesc[stage]!,
      history[stage],
      reached: i <= stageIdx || history.containsKey(stage),
    ));
  }
  if (status == 'LOST') {
    steps.add(JourneyStep(
      _stageLabel['LOST']!,
      _stageDesc['LOST']!,
      history['LOST'],
      reached: true,
    ));
  }

  return (steps, steps.lastIndexWhere((s) => s.reached));
}

enum _Mark { done, current, future }

/// The rendered timeline — also embedded on the profile tab.
class JourneyTimelineView extends StatelessWidget {
  final Journey journey;
  const JourneyTimelineView({super.key, required this.journey});

  @override
  Widget build(BuildContext context) {
    final (steps, current) = journeyTimeline(journey);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < steps.length; i++)
          _TimelineRow(
            step: steps[i],
            state: i == current
                ? _Mark.current
                : (steps[i].reached ? _Mark.done : _Mark.future),
            last: i == steps.length - 1,
          ),
      ],
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final JourneyStep step;
  final _Mark state;
  final bool last;
  const _TimelineRow({required this.step, required this.state, required this.last});

  @override
  Widget build(BuildContext context) {
    final reached = state != _Mark.future;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                _marker(),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      color: state == _Mark.done ? terra.withValues(alpha: 0.35) : line,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          step.label,
                          style: bodyText(
                            14.5,
                            color: reached ? ink : inkFaint,
                            weight: state == _Mark.current ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                      if (reached && step.at != null)
                        Text(formatDay(step.at), style: bodyText(12, color: inkFaint)),
                    ],
                  ),
                  if (state == _Mark.current && step.description.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(step.description, style: bodyText(13)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _marker() => switch (state) {
        _Mark.done => Container(
            height: 20,
            width: 20,
            decoration: const BoxDecoration(color: terra, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 13, color: Colors.white),
          ),
        _Mark.current => Container(
            height: 20,
            width: 20,
            decoration: BoxDecoration(
              color: terra.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Container(
                height: 9,
                width: 9,
                decoration: const BoxDecoration(color: terra, shape: BoxShape.circle),
              ),
            ),
          ),
        _Mark.future => Container(
            height: 20,
            width: 20,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: inkFaint.withValues(alpha: 0.45), width: 1.5),
            ),
          ),
      };
}

// ---- brief nudge ------------------------------------------------------------

class _BriefCard extends StatelessWidget {
  final int percent;
  const _BriefCard({required this.percent});

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      tinted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                height: 62,
                width: 62,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: percent / 100,
                        strokeWidth: 6,
                        strokeCap: StrokeCap.round,
                        color: terra,
                        backgroundColor: surface,
                      ),
                    ),
                    Text('$percent%', style: display(15)),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Complete your profile', style: display(17)),
                    const SizedBox(height: 6),
                    Text(
                      'We asked only the essentials at signup. Tell us how you '
                      'live, so your designer starts with a real picture.',
                      style: bodyText(13.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          PrimaryButton(
            label: percent == 0 ? 'Get started' : 'Continue',
            onPressed: () => openBriefWizard(context),
          ),
        ],
      ),
    );
  }
}
