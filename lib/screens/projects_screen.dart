import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// Journey timeline and brief-completion helpers shared by the My Designs
/// workspace and Profile.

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

enum JourneyMark { done, current, future }

/// One numbered row in the Methodology style (Explore). Used for the
/// customer's real journey and for the static methodology steps.
class MethodStep extends StatelessWidget {
  final int number;
  final String title;
  final String? body;
  final DateTime? at;
  final JourneyMark state;
  const MethodStep({
    super.key,
    required this.number,
    required this.title,
    this.body,
    this.at,
    this.state = JourneyMark.future,
  });

  @override
  Widget build(BuildContext context) {
    final current = state == JourneyMark.current;
    final (badgeBg, badgeFg) = switch (state) {
      JourneyMark.current => (terraDeep, Colors.white),
      JourneyMark.done => (terraDeep.withValues(alpha: 0.14), terraDeep),
      JourneyMark.future => (const Color(0xFFEDE3DF), ink),
    };
    return Semantics(
      label: '${state == JourneyMark.done ? 'Done' : current ? 'Current step' : 'Upcoming'}: $title',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: badgeBg, borderRadius: const BorderRadius.all(Radius.circular(10))),
            child: state == JourneyMark.done
                ? const Icon(Icons.check_rounded, size: 18, color: terraDeep)
                : Text(number.toString().padLeft(2, '0'), style: bodyText(12.5, color: badgeFg, weight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text(title,
                      style: display(17, color: state == JourneyMark.future && body == null ? inkMuted : ink,
                          weight: current ? FontWeight.w700 : FontWeight.w600)),
                ),
                if (at != null && state != JourneyMark.future)
                  Padding(
                    padding: const EdgeInsets.only(left: 8, top: 3),
                    child: Text(formatDay(at), style: bodyText(12, color: inkFaint)),
                  ),
              ]),
              if (body != null && body!.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(body!, style: bodyText(13.5, color: inkMuted)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The customer's design journey in the Methodology style. Only the current
/// step carries its description, like the old timeline.
class JourneyStepsView extends StatelessWidget {
  final Journey journey;
  const JourneyStepsView({super.key, required this.journey});

  @override
  Widget build(BuildContext context) {
    final (steps, current) = journeyTimeline(journey);
    return Column(children: [
      for (var i = 0; i < steps.length; i++)
        MethodStep(
          number: i + 1,
          title: steps[i].label,
          body: i == current ? steps[i].description : null,
          at: steps[i].at,
          state: i == current
              ? JourneyMark.current
              : steps[i].reached
                  ? JourneyMark.done
                  : JourneyMark.future,
        ),
    ]);
  }
}
