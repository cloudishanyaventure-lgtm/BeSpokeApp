import 'package:bespoke_customer/models.dart';
import 'package:bespoke_customer/screens/projects_screen.dart';
import 'package:flutter_test/flutter_test.dart';

Journey _journey({
  required List<String> route,
  required String status,
  List<String> stages = const ['NEW_INQUIRY'],
}) =>
    Journey.fromJson({
      'lead': {
        'id': 1,
        'status': status,
        'createdAt': '2026-07-01T09:00:00Z',
        'stageHistory': [
          for (final s in stages) {'stage': s, 'at': '2026-07-02T09:00:00Z'},
        ],
      },
      'company': {'name': 'Studio Nine'},
      'routeHistory': [
        for (final s in route) {'state': s, 'at': '2026-07-01T10:00:00Z'},
      ],
    });

void main() {
  test('unreached route steps never read as done', () {
    // Fresh signup: the request comes first, then only POOL has happened, so
    // the two later route steps are still hollow.
    final (steps, current) = journeyTimeline(
      _journey(route: ['POOL'], status: 'NEW_INQUIRY'),
    );
    expect(steps[0].label, 'Request received');
    expect(steps[0].reached, isTrue);
    expect(steps[1].reached, isTrue); // With BeSpoke
    expect(steps[2].reached, isFalse); // Matched with a studio
    expect(steps[3].reached, isFalse); // Studio accepted
    expect(current, 1); // With BeSpoke — matching in progress
    expect(steps.last.reached, isFalse); // Project confirmed
  });

  test('pipeline progress implies every earlier stage', () {
    final (steps, current) = journeyTimeline(_journey(
      route: ['POOL', 'TRANSFERRED', 'ACCEPTED'],
      status: 'PROPOSAL_SENT',
      stages: ['NEW_INQUIRY'],
    ));
    expect(steps[2].label, 'Matched with Studio Nine');
    expect(steps.take(4).every((s) => s.reached), isTrue);
    expect(steps[current].label, 'Proposal shared');
    expect(steps[current - 1].reached, isTrue); // Site visit, implied
    expect(steps[current + 1].reached, isFalse); // Finalising scope
  });

  test('a lost lead ends on its own step', () {
    final (steps, current) = journeyTimeline(_journey(
      route: ['POOL'],
      status: 'LOST',
      stages: ['NEW_INQUIRY', 'CONTACTED', 'LOST'],
    ));
    expect(current, steps.length - 1);
    expect(steps.last.label, 'Closed');
    expect(steps[4].reached, isTrue); // Designer reached out, from history
  });

  test('brief ring counts filled fields', () {
    expect(briefPercent(null), 0);
    expect(briefPercent(RequirementForm.fromJson({'status': 'DRAFT'})), 0);
    expect(
      briefPercent(RequirementForm.fromJson({
        'status': 'DRAFT',
        'spaceType': 'Apartment',
        'renovationReason': '  ', // blank does not count
        'wfhMembers': 0, // zero is an answer
        'rooms': [
          {'id': 1, 'roomType': 'KITCHEN'},
        ],
      })),
      25, // 3 of 12
    );
  });
}
