import 'dart:convert';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

/// The customer's requirement wizard, in-app. Same three steps and the same
/// endpoints as the website's /welcome flow — property, household, rooms —
/// autosaving whenever the step changes.
///
/// Pops `true` when anything was written, so callers can refresh.

/// Bumped whenever the brief is saved, from any entry point. The shell keeps
/// Explore/Designs/My Projects/Profile alive at once (IndexedStack), so a
/// save on one tab's copy of the wizard would otherwise leave the others'
/// cached brief/journey state stale until that specific screen's own
/// `onSaved` happened to fire. Listen to this instead of relying only on
/// `onSaved` when a screen's brief-derived UI needs to stay in sync with
/// saves made elsewhere.
final briefVersion = ValueNotifier<int>(0);

/// Opens the wizard and calls [onSaved] if anything was written — every
/// entry point (brief screen, projects nudge, shop banner) goes through here.
Future<void> openBriefWizard(
  BuildContext context, {
  VoidCallback? onSaved,
}) async {
  final generation = Api.projectGeneration;
  final saved = await Navigator.of(
    context,
  ).push<bool>(MaterialPageRoute(builder: (_) => const BriefWizardScreen()));
  if (saved == true && generation == Api.projectGeneration) {
    briefVersion.value++;
    onSaved?.call();
  }
}

// ---- option lists (served from /api/public/options, like the web wizard) ----

List<String> get _segments =>
    optionLabels('PROJECT_SEGMENT', const ['Residential', 'Commercial']);

// Space type stores the PROPERTY_TYPE label, matching the web wizard.
List<String> get _spaceTypes => propertyTypes.values.toList();

List<String> get _residentialScopes => optionLabels('RESIDENTIAL_SCOPE', const [
  'Full home interiors',
  'Renovation of selected rooms',
  'Modular kitchen & wardrobes',
  'Styling & decor refresh',
  'Home office setup',
]);

List<String> get _commercialScopes => optionLabels('COMMERCIAL_SCOPE', const [
  'Commercial fit-out',
  'Full office interiors',
  'Styling & decor refresh',
]);

// Not admin-managed — the web wizard hardcodes these too.
const _floorOptions = ['1', '2', '3', '4+'];

List<String> get _occupancyOptions => optionLabels('OCCUPANCY', const [
  'Occupied — living in the space',
  'Vacant — possession taken',
  'Under construction / awaiting possession',
]);

List<String> get _guestFrequency => optionLabels('GUEST_FREQUENCY', const [
  'Rarely',
  'Monthly',
  'Weekly',
  'Almost daily',
]);

/// The blurbs are app copy, not server data — keyed by room type, with a
/// generic line for rooms the admin adds later.
const _roomBlurbs = {
  'LIVING_ROOM': 'Where everyone gathers',
  'KITCHEN': 'The working heart',
  'MASTER_BEDROOM': 'Your retreat',
  'BEDROOM': 'Guest & family rooms',
  'KIDS_ROOM': 'Play, study, sleep',
  'BATHROOM': 'Wet areas & fittings',
  'DINING': 'Meals & hosting',
  'STUDY': 'Focus & calls',
  'BALCONY': 'A breath of outdoors',
  'TERRACE': 'Open-air living',
  'POOJA': 'A quiet, sacred corner',
  'FOYER': 'First impressions',
};

const _fallbackRoomChoices = <({String roomType, String label, String blurb})>[
  (
    roomType: 'LIVING_ROOM',
    label: 'Living room',
    blurb: 'Where everyone gathers',
  ),
  (roomType: 'KITCHEN', label: 'Kitchen', blurb: 'The working heart'),
  (roomType: 'MASTER_BEDROOM', label: 'Master bedroom', blurb: 'Your retreat'),
  (roomType: 'BEDROOM', label: 'Bedroom', blurb: 'Guest & family rooms'),
  (roomType: 'KIDS_ROOM', label: "Kids' room", blurb: 'Play, study, sleep'),
  (roomType: 'BATHROOM', label: 'Bathroom', blurb: 'Wet areas & fittings'),
  (roomType: 'DINING', label: 'Dining area', blurb: 'Meals & hosting'),
  (roomType: 'STUDY', label: 'Study / home office', blurb: 'Focus & calls'),
  (roomType: 'BALCONY', label: 'Balcony', blurb: 'A breath of outdoors'),
  (roomType: 'TERRACE', label: 'Terrace & garden', blurb: 'Open-air living'),
  (roomType: 'POOJA', label: 'Pooja room', blurb: 'A quiet, sacred corner'),
  (roomType: 'FOYER', label: 'Foyer / entrance', blurb: 'First impressions'),
];

List<({String roomType, String label, String blurb})> get roomChoices {
  final options = platformOptions['ROOM_CHOICE'];
  if (options == null || options.isEmpty) return _fallbackRoomChoices;
  return [
    for (final o in options)
      (
        roomType: o.value,
        label: o.label,
        blurb: _roomBlurbs[o.value] ?? 'Part of your project',
      ),
  ];
}

const _multiInstance = {'BEDROOM', 'BATHROOM'};

/// Every scalar the form holds. The server replaces the whole set on each save,
/// so fields this wizard never edits (style, budget — staff-filled) still have
/// to be read back and sent along or they would be wiped.
const briefScalarKeys = [
  'projectSegment',
  'spaceType',
  'projectType',
  'scopeOfWork',
  'numberOfFloors',
  'totalAreaSqft',
  'desiredStartDate',
  'desiredCompletionDate',
  'occupancyStatus',
  'renovationReason',
  'totalAdults',
  'seniorCitizens',
  'kidsDetails',
  'wfhMembers',
  'guestFrequency',
  'accessibilityNeeds',
  'allergies',
  'petsKids',
  'preferredStyle',
  'secondaryStyle',
  'stylesToAvoid',
  'inspirationLinks',
  'colourPalette',
  'woodTone',
  'metalFinish',
  'flooringPreference',
  'sustainabilityPreference',
  'materialsToAvoid',
  'localHandcraftedPreference',
  'budgetRange',
  'budgetFlexibility',
  'paymentMilestonePreference',
  'clientSourcedItems',
  'priorityAreas',
  'targetMoveInDate',
  'fixedDeadlines',
  'siteAccess',
  'societyApproval',
  'structuralChanges',
  'elevatorRestrictions',
];

// ---- kids: "Boy, 7; Girl, 4" is the stored shape, same as the web ----------

typedef Kid = ({String gender, String age});

List<Kid> parseKids(String? stored) {
  if (stored == null || stored.trim().isEmpty) return [];
  return [
    for (final part in stored.split(';'))
      if (part.trim().isNotEmpty)
        (
          gender: part.split(',').first.trim().isEmpty
              ? 'Boy'
              : part.split(',').first.trim(),
          age: part.split(',').skip(1).join(',').trim(),
        ),
  ];
}

String? serializeKids(List<Kid> kids) => kids.isEmpty
    ? null
    : kids.map((k) => '${k.gender}, ${k.age}'.trim()).join('; ');

// ---- rooms ------------------------------------------------------------------

int _choiceIndex(String? roomType) {
  final i = roomChoices.indexWhere((c) => c.roomType == roomType);
  return i == -1 ? roomChoices.length : i;
}

/// Trailing number on "Bedroom 3"; unnumbered labels are the first instance.
int _instanceNo(String label) =>
    int.tryParse(RegExp(r'(\d+)$').firstMatch(label)?.group(1) ?? '') ?? 1;

/// Catalogue order, then instance number — what the studio sees on the web.
List<Map<String, dynamic>> orderRooms(List<Map<String, dynamic>> rooms) {
  final sorted = [...rooms];
  sorted.sort((a, b) {
    final byType = _choiceIndex(
      a['roomType'] as String?,
    ).compareTo(_choiceIndex(b['roomType'] as String?));
    if (byType != 0) return byType;
    return _instanceNo('${a['label']}').compareTo(_instanceNo('${b['label']}'));
  });
  return sorted;
}

String instanceLabel(String base, int index) =>
    index == 0 ? base : '$base ${index + 1}';

/// Per-room detail the designer fills in on the web. The wizard never edits it
/// but the rooms endpoint replaces wholesale, so it has to be sent back.
const _roomDetailKeys = [
  'floor',
  'familyMember',
  'primaryUse',
  'mustHaves',
  'reuseFurniture',
  'storageNeeds',
  'colorPreference',
  'specialRequirements',
  'notes',
  'heightFt',
  'lengthFt',
  'widthFt',
  'depthFt',
];

/// What the rooms endpoint accepts — server-owned fields (id, sortOrder) and
/// items missing their required category/item are dropped rather than echoed
/// back, where they would fail validation and block the whole save.
List<Map<String, dynamic>> roomsPayload(List<Map<String, dynamic>> rooms) => [
  for (final room in rooms)
    {
      'roomType': room['roomType'],
      'label': room['label'],
      for (final key in _roomDetailKeys)
        if (room[key] != null) key: room[key],
      'items': [
        for (final item in (room['items'] as List? ?? const []))
          if (item is Map &&
              '${item['category'] ?? ''}'.trim().isNotEmpty &&
              '${item['item'] ?? ''}'.trim().isNotEmpty)
            {
              'category': item['category'],
              'item': item['item'],
              'note': item['note'],
            },
      ],
    },
];

// ---- screen -----------------------------------------------------------------

class BriefWizardScreen extends StatefulWidget {
  const BriefWizardScreen({
    super.key,
    this.loadForm,
    this.saveScalars,
    this.saveRoomList,
    this.submitForm,
  });

  final Future<RequirementForm?> Function()? loadForm;
  final Future<void> Function(Map<String, dynamic>)? saveScalars;
  final Future<void> Function(List<Map<String, dynamic>>)? saveRoomList;
  final Future<void> Function()? submitForm;

  @override
  State<BriefWizardScreen> createState() => _BriefWizardScreenState();
}

class _BriefWizardScreenState extends State<BriefWizardScreen> {
  final int? _leadId = Api.selectedLeadId.value;
  final int _session = Api.sessionVersion;
  final int _generation = Api.projectGeneration;
  late Future<void> _prefill = _load();

  final Map<String, dynamic> _scalars = {};
  List<Map<String, dynamic>> _rooms = [];

  /// Rooms toggled off keep their details here in case they come back on —
  /// the rooms endpoint replaces wholesale, so a stray tap would drop them.
  final Map<String, Map<String, dynamic>> _stash = {};

  int _step = 0; // 0 property · 1 household · 2 rooms
  bool _alreadySubmitted = false;
  bool _locked = false;
  bool _busy = false;
  bool _dirty = false;
  bool _done = false;
  bool _loaded = false;
  bool _allowPop = false;
  bool _askingToExit = false;
  String _savedScalars = '{}';
  String _savedRooms = '[]';

  bool get _hasUnsaved =>
      _loaded &&
      (jsonEncode(_scalars) != _savedScalars ||
          jsonEncode(roomsPayload(_rooms)) != _savedRooms);

  void _ensureScope() {
    if (_session != Api.sessionVersion ||
        _generation != Api.projectGeneration) {
      throw ApiException(
        'The selected project changed. Reopen its brief to continue.',
        0,
      );
    }
  }

  String? _error;
  String? _saveNote;

  Future<void> _load() async {
    _loaded = false;
    final form =
        await (widget.loadForm?.call() ?? Api.requirementForm(leadId: _leadId));
    _ensureScope();
    if (!mounted) return;
    _scalars.clear();
    _rooms = [];
    if (form != null) {
      for (final key in briefScalarKeys) {
        final value = form.raw[key];
        if (value != null) _scalars[key] = value;
      }
      _rooms = orderRooms([
        for (final room in (form.raw['rooms'] as List? ?? const []))
          Map<String, dynamic>.from(room as Map),
      ]);
      _alreadySubmitted = form.submitted;
      _locked = form.approved || form.locked;
    }
    setState(() {
      _loaded = true;
      _savedScalars = jsonEncode(_scalars);
      _savedRooms = jsonEncode(roomsPayload(_rooms));
    });
  }

  // ---- saving ----

  void _onSaveError(Object error) {
    if (!mounted) return;
    setState(() {
      if (error is ApiException && error.status == 409) {
        _locked = true;
        _saveNote = null;
      } else {
        _saveNote =
            "Couldn't save just now — your answers stay on screen and "
            'we retry at the next step.';
      }
    });
  }

  Future<void> _writeScalars() async {
    _ensureScope();
    final snapshot = Map<String, dynamic>.from(
      jsonDecode(jsonEncode(_scalars)) as Map,
    );
    if (widget.saveScalars != null) {
      await widget.saveScalars!(snapshot);
    } else {
      await Api.saveRequirementForm(snapshot, leadId: _leadId);
    }
    _ensureScope();
    _savedScalars = jsonEncode(snapshot);
    _dirty = true;
  }

  Future<void> _writeRooms() async {
    _ensureScope();
    final snapshot = (jsonDecode(jsonEncode(roomsPayload(_rooms))) as List)
        .cast<Map<String, dynamic>>();
    if (widget.saveRoomList != null) {
      await widget.saveRoomList!(snapshot);
    } else {
      await Api.saveRooms(snapshot, leadId: _leadId);
    }
    _ensureScope();
    _savedRooms = jsonEncode(snapshot);
    _dirty = true;
  }

  Future<bool> _persist(int step) async {
    if (!_loaded || _busy) return false;
    if (_locked) return true;
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; });
    try {
      if (step == 2) {
        await _writeRooms();
      } else {
        await _writeScalars();
      }
      if (!mounted) return false;
      setState(() { _saveNote = null; });
      return true;
    } catch (e) {
      _onSaveError(e);
      return false;
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  void _close() {
    setState(() { _allowPop = true; });
    Navigator.of(context).pop(_dirty);
  }

  Future<void> _requestExit() async {
    if (_busy || _askingToExit) return;
    if (!_hasUnsaved || _locked) {
      _close();
      return;
    }
    _askingToExit = true;
    final save = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Save your brief?'),
        content: const Text(
          'Save your latest answers before leaving, or discard the unsaved changes.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Discard changes'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Save & exit'),
          ),
        ],
      ),
    );
    _askingToExit = false;
    if (!mounted || save == null) return;
    if (save) {
      await _saveAndExit();
    } else {
      _close();
    }
  }

  Future<void> _saveAndExit() async {
    if (!_loaded || _busy) return;
    if (_locked) {
      _close();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() { _busy = true; });
    try {
      await _writeScalars();
      await _writeRooms();
      if (mounted) _close();
    } catch (e) {
      _onSaveError(e);
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  // ---- navigation ----

  Future<void> _next() async {
    if (!_loaded || _busy) return;
    if (_step == 0 &&
        (_scalars['projectSegment'] == null ||
            _scalars['scopeOfWork'] == null)) {
      setState(
        () =>
            _error = 'Pick a project segment and a scope of work to continue.',
      );
      return;
    }
    if (!await _persist(_step) || !mounted) return;
    setState(() {
      _error = null;
      _step++;
    });
  }

  Future<void> _back() async {
    if (_busy) return;
    if (_step == 0) {
      await _requestExit();
      return;
    }
    if (!await _persist(_step) || !mounted) return;
    setState(() {
      _error = null;
      _step--;
    });
  }

  Future<void> _finish() async {
    if (!_loaded || _busy || _locked) return;
    if (_rooms.isEmpty) {
      setState(
        () => _error =
            "Select at least one room so we know what we're designing.",
      );
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _writeScalars();
      await _writeRooms();
      _ensureScope();
      if (!_alreadySubmitted) {
        if (widget.submitForm != null) {
          await widget.submitForm!();
        } else {
          await Api.submitRequirementForm(leadId: _leadId);
        }
      }
      if (!mounted) return;
      if (_alreadySubmitted) {
        _close();
        messenger.showSnackBar(
          const SnackBar(content: Text('Your brief has been updated.')),
        );
      } else {
        setState(() { _done = true; });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (e is ApiException && e.status == 409) {
          _locked = true;
        } else {
          _error = userMessage(e);
        }
      });
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  // ---- build ----

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _allowPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _requestExit();
      },
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: bg,
          elevation: 0,
          scrolledUnderElevation: 0,
          title: Text(_done ? 'All set' : 'Your brief', style: display(18)),
          actions: [
            if (!_done)
              TextButton(
                onPressed: !_loaded || _busy ? null : _saveAndExit,
                child: const Text('Save & exit'),
              ),
          ],
          bottom: _done
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(3),
                  child: LinearProgressIndicator(
                    value: (_step + 1) / 3,
                    minHeight: 3,
                  ),
                ),
        ),
        body: AbsorbPointer(
          absorbing: _busy,
          child: FutureBuilder<void>(
            future: _prefill,
            builder: (context, snap) {
              if (snap.connectionState == ConnectionState.waiting) {
                return const LoadingView(message: 'Loading your brief');
              }
              if (snap.hasError) {
                return ErrorView(
                  userMessage(snap.error),
                  onRetry: () => setState(() { _prefill = _load(); }),
                );
              }
              if (_done) return const _Celebration();
              return ListView(
                key: ValueKey(_step),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                children: [
                  if (_locked) ...[
                    const _Notice(
                      'Your brief is locked now that it is approved or a proposal is in '
                      'motion — message your designer to change anything.',
                    ),
                    const SizedBox(height: 18),
                  ],
                  switch (_step) {
                    0 => _propertyStep(),
                    1 => _householdStep(),
                    _ => _roomsStep(),
                  },
                ],
              );
            },
          ),
        ),
        bottomNavigationBar: _done ? null : _footer(),
      ),
    );
  }

  Widget _footer() => SafeArea(
    minimum: const EdgeInsets.fromLTRB(20, 0, 20, 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1),
        const SizedBox(height: 12),
        if (_error != null || _saveNote != null) ...[
          Text(
            _error ?? _saveNote!,
            textAlign: TextAlign.center,
            style: bodyText(12.5, color: _error != null ? bad : inkFaint),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            OutlineButton(
              label: _step == 0 ? 'Close' : 'Back',
              expand: false,
              onPressed: _busy ? null : _back,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _step < 2
                  ? PrimaryButton(
                      label: 'Next',
                      onPressed: !_loaded || _busy ? null : _next,
                    )
                  : PrimaryButton(
                      label: _alreadySubmitted
                          ? 'Save changes'
                          : 'Submit my brief',
                      busy: _busy,
                      onPressed: !_loaded || _locked || _busy ? null : _finish,
                    ),
            ),
          ],
        ),
      ],
    ),
  );

  // ---- step 1 · property & project ----

  Widget _propertyStep() {
    final scopes = _scalars['projectSegment'] == 'Commercial'
        ? _commercialScopes
        : _residentialScopes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepTitle(
          'Your property & project',
          "The bones of the brief — what the space is, and how far we're going.",
        ),
        _field(
          'Project segment',
          _chips(
            _segments,
            _scalars['projectSegment'] as String?,
            (v) => setState(() {
              _scalars['projectSegment'] = v;
              // A scope from the other segment's list no longer applies.
              final next = v == 'Commercial'
                  ? _commercialScopes
                  : _residentialScopes;
              if (!next.contains(_scalars['scopeOfWork'])) {
                _scalars['scopeOfWork'] = null;
              }
            }),
          ),
        ),
        _field(
          'Space type',
          _dropdown('spaceType', _spaceTypes),
          optional: true,
        ),
        _field(
          'Scope of work',
          _chips(
            scopes,
            _scalars['scopeOfWork'] as String?,
            (v) => setState(() => _scalars['scopeOfWork'] = v),
          ),
        ),
        _field(
          'Total carpet area',
          TextFormField(
            key: const ValueKey('totalAreaSqft'),
            initialValue: _scalars['totalAreaSqft']?.toString() ?? '',
            enabled: !_locked,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              hintText: 'e.g. 1400',
              suffixText: 'sq ft',
            ),
            onChanged: (v) =>
                _scalars['totalAreaSqft'] = int.tryParse(v.trim()),
          ),
          optional: true,
          hint: 'Approximate is fine.',
        ),
        _field(
          'Floors',
          _dropdown('numberOfFloors', _floorOptions),
          optional: true,
        ),
        _field(
          'Occupancy',
          _chips(
            _occupancyOptions,
            _scalars['occupancyStatus'] as String?,
            (v) => setState(() => _scalars['occupancyStatus'] = v),
          ),
          optional: true,
        ),
        _field(
          'A quick message to your designer',
          _text(
            'renovationReason',
            hint:
                'e.g. Just got possession, growing family, the kitchen has given up…',
            maxLines: 3,
          ),
          optional: true,
        ),
      ],
    );
  }

  // ---- step 2 · household & lifestyle ----

  /// Always re-reads the stored string: two edits between rebuilds would
  /// otherwise write from a stale snapshot and undo each other.
  void _editKid(int index, {String? gender, String? age, bool remove = false}) {
    final rows = parseKids(_scalars['kidsDetails'] as String?);
    if (index >= rows.length) return;
    _scalars['kidsDetails'] = serializeKids([
      for (var i = 0; i < rows.length; i++)
        if (!(remove && i == index))
          i == index
              ? (gender: gender ?? rows[i].gender, age: age ?? rows[i].age)
              : rows[i],
    ]);
  }

  Widget _householdStep() {
    final kids = parseKids(_scalars['kidsDetails'] as String?);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StepTitle(
          'Household & lifestyle',
          'Good design starts with how you actually live — not how a catalogue does.',
        ),
        SectionCard(
          title: 'Who lives here?',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _counterRow('Total adults', 'totalAdults', max: 20),
              const Divider(height: 26),
              _counterRow('Senior citizens', 'seniorCitizens'),
              const Divider(height: 26),
              const MicroLabel('KIDS'),
              for (var i = 0; i < kids.length; i++) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    SizedBox(
                      width: 108,
                      child: DropdownButtonFormField<String>(
                        initialValue: kids[i].gender == 'Girl' ? 'Girl' : 'Boy',
                        isExpanded: true,
                        style: bodyText(15, color: ink),
                        icon: const Icon(
                          Icons.expand_more_rounded,
                          color: inkMuted,
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Boy', child: Text('Boy')),
                          DropdownMenuItem(value: 'Girl', child: Text('Girl')),
                        ],
                        onChanged: _locked
                            ? null
                            : (v) => setState(
                                () => _editKid(i, gender: v ?? 'Boy'),
                              ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('kid-age-$i-${kids.length}'),
                        initialValue: kids[i].age,
                        enabled: !_locked,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Age'),
                        onChanged: (v) => _editKid(i, age: v.trim()),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      onPressed: _locked
                          ? null
                          : () => setState(() => _editKid(i, remove: true)),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: inkFaint,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              OutlineButton(
                label: 'Add a kid',
                icon: Icons.add_rounded,
                expand: false,
                onPressed: _locked
                    ? null
                    : () => setState(() {
                        _scalars['kidsDetails'] = serializeKids([
                          ...parseKids(_scalars['kidsDetails'] as String?),
                          (gender: 'Boy', age: ''),
                        ]);
                      }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _field(
          'How many of you work from home?',
          _counter('wfhMembers'),
          hint: 'Counts anyone who needs a proper desk on most days.',
        ),
        _field(
          'How often do you have guests over?',
          _chips(
            _guestFrequency,
            _scalars['guestFrequency'] as String?,
            (v) => setState(() => _scalars['guestFrequency'] = v),
          ),
          optional: true,
        ),
        _field(
          'Pets or young children?',
          _text(
            'petsKids',
            hint: 'e.g. One indoor cat, a toddler who climbs everything',
          ),
          optional: true,
        ),
        _field(
          'Accessibility needs',
          _text('accessibilityNeeds', hint: 'e.g. Grab bars for grandparents'),
          optional: true,
        ),
        _field(
          'Material or dust allergies?',
          _text(
            'allergies',
            hint: 'e.g. Dust-sensitive — prefer easy-clean surfaces',
          ),
          optional: true,
        ),
      ],
    );
  }

  // ---- step 3 · rooms ----

  int _countOf(String roomType) =>
      _rooms.where((r) => r['roomType'] == roomType).length;

  void _addRoom(String roomType, String base) {
    final label = instanceLabel(base, _countOf(roomType));
    setState(() {
      _rooms = orderRooms([
        ..._rooms,
        _stash.remove('$roomType|$label') ??
            {
              'roomType': roomType,
              'label': label,
              'items': <Map<String, dynamic>>[],
            },
      ]);
      _error = null;
    });
  }

  void _removeRoom(String roomType) {
    final instances = _rooms.where((r) => r['roomType'] == roomType).toList();
    if (instances.isEmpty) return;
    final last = instances.last;
    setState(() {
      _stash['$roomType|${last['label']}'] = last;
      _rooms = [
        for (final room in _rooms)
          if (!identical(room, last)) room,
      ];
    });
  }

  Widget _roomsStep() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const _StepTitle(
        'Which rooms are we designing?',
        'Pick everything in scope — your designer goes through the details of '
            'each room with you.',
      ),
      SectionCard(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (var i = 0; i < roomChoices.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              _RoomRow(
                choice: roomChoices[i],
                count: _countOf(roomChoices[i].roomType),
                multi: _multiInstance.contains(roomChoices[i].roomType),
                enabled: !_locked,
                onToggle: () {
                  final type = roomChoices[i].roomType;
                  if (_countOf(type) == 0) {
                    _addRoom(type, roomChoices[i].label);
                  } else {
                    while (_countOf(type) > 0) {
                      _removeRoom(type);
                    }
                  }
                },
                onAdd: () =>
                    _addRoom(roomChoices[i].roomType, roomChoices[i].label),
                onRemove: () => _removeRoom(roomChoices[i].roomType),
              ),
            ],
          ],
        ),
      ),
    ],
  );

  // ---- small builders ----

  Widget _field(
    String label,
    Widget child, {
    bool optional = false,
    String? hint,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: MicroLabel(label.toUpperCase())),
            if (optional) const MicroLabel('OPTIONAL'),
          ],
        ),
        const SizedBox(height: 8),
        child,
        if (hint != null) ...[
          const SizedBox(height: 6),
          Text(hint, style: bodyText(12, color: inkFaint)),
        ],
      ],
    ),
  );

  Widget _chips(
    List<String> options,
    String? value,
    ValueChanged<String?> onChanged,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final option in options)
        ChoiceChip(
          label: Text(option),
          selected: value == option,
          showCheckmark: false,
          backgroundColor: surface,
          selectedColor: terra,
          side: BorderSide(color: value == option ? terra : line),
          labelStyle: bodyText(
            13,
            color: value == option ? Colors.white : ink,
            weight: FontWeight.w500,
          ),
          onSelected: _locked
              ? null
              : (_) => onChanged(value == option ? null : option),
        ),
    ],
  );

  Widget _dropdown(String key, List<String> options) =>
      DropdownButtonFormField<String>(
        initialValue: options.contains(_scalars[key])
            ? _scalars[key] as String
            : null,
        isExpanded: true,
        hint: Text('Select', style: bodyText(15, color: inkFaint)),
        style: bodyText(15, color: ink),
        icon: const Icon(Icons.expand_more_rounded, color: inkMuted),
        items: [
          for (final option in options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: _locked ? null : (v) => setState(() => _scalars[key] = v),
      );

  Widget _text(String key, {String? hint, int maxLines = 1}) => TextFormField(
    key: ValueKey(key),
    initialValue: (_scalars[key] ?? '') as String,
    enabled: !_locked,
    maxLines: maxLines,
    textCapitalization: TextCapitalization.sentences,
    decoration: InputDecoration(hintText: hint),
    onChanged: (v) => _scalars[key] = v.trim().isEmpty ? null : v.trim(),
  );

  Widget _counter(String key, {int max = 10}) => _Counter(
    value: (_scalars[key] as num?)?.toInt() ?? 0,
    max: max,
    enabled: !_locked,
    onChanged: (v) => setState(() => _scalars[key] = v),
  );

  Widget _counterRow(String label, String key, {int max = 10}) => Row(
    children: [
      Expanded(
        child: Text(label, style: bodyText(14, color: ink)),
      ),
      _counter(key, max: max),
    ],
  );
}

// ---- pieces -----------------------------------------------------------------

class _StepTitle extends StatelessWidget {
  final String title;
  final String sub;
  const _StepTitle(this.title, this.sub);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: display(26, height: 1.2)),
        const SizedBox(height: 8),
        Text(sub, style: bodyText(13.5)),
      ],
    ),
  );
}

class _Notice extends StatelessWidget {
  final String message;
  const _Notice(this.message);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    decoration: const BoxDecoration(color: warnSoft, borderRadius: cardRadius),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.lock_outline_rounded, size: 18, color: warn),
        const SizedBox(width: 12),
        Expanded(
          child: Text(message, style: bodyText(13, color: warn)),
        ),
      ],
    ),
  );
}

class _Counter extends StatelessWidget {
  final int value;
  final int max;
  final bool enabled;
  final ValueChanged<int> onChanged;
  const _Counter({
    required this.value,
    required this.onChanged,
    this.max = 10,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: line),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Decrease',
          onPressed: enabled && value > 0 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_rounded, size: 18),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: display(15),
          ),
        ),
        IconButton(
          tooltip: 'Increase',
          onPressed: enabled && value < max ? () => onChanged(value + 1) : null,
          icon: const Icon(Icons.add_rounded, size: 18),
        ),
      ],
    ),
  );
}

class _RoomRow extends StatelessWidget {
  final ({String roomType, String label, String blurb}) choice;
  final int count;
  final bool multi;
  final bool enabled;
  final VoidCallback onToggle;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  const _RoomRow({
    required this.choice,
    required this.count,
    required this.multi,
    required this.enabled,
    required this.onToggle,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    return InkWell(
      onTap: enabled ? onToggle : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              height: 20,
              width: 20,
              decoration: BoxDecoration(
                color: active ? terra : surface,
                shape: BoxShape.circle,
                border: Border.all(color: active ? terra : line),
              ),
              child: active
                  ? const Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    choice.label,
                    style: bodyText(14.5, color: ink, weight: FontWeight.w500),
                  ),
                  Text(choice.blurb, style: bodyText(12, color: inkFaint)),
                ],
              ),
            ),
            if (multi && active)
              _Counter(
                value: count,
                max: 8,
                enabled: enabled,
                onChanged: (v) => v > count ? onAdd() : onRemove(),
              ),
          ],
        ),
      ),
    );
  }
}

/// Post-submit screen — the app's version of the website's celebration.
class _Celebration extends StatelessWidget {
  const _Celebration();

  static const _next = [
    (
      'We review your brief',
      'Your designer reads every word before anything is sketched.',
    ),
    (
      'A call to align',
      "You'll talk through direction, budget and what matters most.",
    ),
    ('Site visit', 'We measure, photograph and verify before the proposal.'),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(28, 40, 28, 32),
    children: [
      Center(
        child: Container(
          height: 62,
          width: 62,
          decoration: const BoxDecoration(
            color: goodSoft,
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.check_rounded, color: good, size: 30),
        ),
      ),
      const SizedBox(height: 24),
      Text(
        'Your brief is with the studio.',
        textAlign: TextAlign.center,
        style: display(26, height: 1.25),
      ),
      const SizedBox(height: 10),
      Text(
        "Thank you for the detail — it's exactly what makes the design yours. "
        "Here's what happens next.",
        textAlign: TextAlign.center,
        style: bodyText(14),
      ),
      const SizedBox(height: 30),
      for (var i = 0; i < _next.length; i++) ...[
        if (i > 0) const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 26,
              width: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: surfaceTint,
                shape: BoxShape.circle,
              ),
              child: Text('${i + 1}', style: display(12, color: terra)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _next[i].$1,
                    style: bodyText(14, color: ink, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(_next[i].$2, style: bodyText(13)),
                ],
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 34),
      PrimaryButton(
        label: 'Go to my project',
        onPressed: () => Navigator.of(context).pop(true),
      ),
    ],
  );
}
