import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'brief_wizard_screen.dart';
import 'chat_screen.dart';
import 'discover_screens.dart';

/// Talk to a live designer — API_CONTRACT_SHOP_CONSULT_LIVE §3.

/// A designer took the project: the workspace re-reads the journey (it
/// listens to [briefVersion]) so the studio panel and chat unlock.
void _projectAssigned() => briefVersion.value++;

/// "Ring everyone" (§3A) as a bottom sheet. Closing it only stops polling;
/// the server escalates the request on its own.
Future<void> ringDesigners(BuildContext context, {Future<LiveConnect> Function()? start, Future<LiveConnect> Function(int id)? poll}) {
  if (Api.selectedLeadId.value == null) return needsProject(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RingSheet(start: start ?? Api.liveConnect, poll: poll ?? Api.liveConnectStatus),
  );
}

Future<void> needsProject(BuildContext context) => showDialog<void>(
  context: context,
  builder: (c) => AlertDialog(
    title: const Text('Start your brief first'),
    content: const Text('A 2-minute brief tells the designer what you need before they call.'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(c), child: const Text('Not now')),
      FilledButton(
        onPressed: () {
          Navigator.pop(c);
          openBriefWizard(context);
        },
        child: const Text('Start brief'),
      ),
    ],
  ),
);

class _RingSheet extends StatefulWidget {
  final Future<LiveConnect> Function() start;
  final Future<LiveConnect> Function(int id) poll;
  const _RingSheet({required this.start, required this.poll});
  @override
  State<_RingSheet> createState() => _RingSheetState();
}

class _RingSheetState extends State<_RingSheet> {
  LiveConnect? _request;
  ApiException? _conflict;
  Object? _error;
  Timer? _poll;
  Timer? _tick;
  bool _polling = false;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _begin() async {
    setState(() {
      _error = null;
      _conflict = null;
    });
    try {
      _apply(await widget.start());
      if (!mounted || _request?.status != 'PENDING') return;
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _refresh());
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => e.status == 409 ? _conflict = e : _error = e);
    } catch (e) {
      if (mounted) setState(() { _error = e; });
    }
  }

  Future<void> _refresh() async {
    final id = _request?.id;
    if (id == null || _polling) return;
    _polling = true;
    try {
      _apply(await widget.poll(id));
    } catch (_) {
      // A missed poll is retried on the next tick.
    } finally {
      _polling = false;
    }
  }

  void _apply(LiveConnect r) {
    // A late response never overrides a final status.
    if (!mounted || (_request != null && _request!.status != 'PENDING')) return;
    if (r.status != 'PENDING') {
      _poll?.cancel();
      _tick?.cancel();
      if (r.status == 'ACCEPTED') _projectAssigned();
    }
    setState(() { _request = r; });
  }

  void _openChat() {
    Navigator.of(context)
      ..pop()
      ..push(MaterialPageRoute(builder: (_) => const ChatScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final r = _request;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: switch ((r?.status, _conflict, _error)) {
              (_, final ApiException c?, _) => _state(
                Icons.info_outline_rounded,
                c.message,
                null,
                // 409 "already with {studio}" — chat with them instead.
                c.message.contains('already with')
                    ? PrimaryButton(label: 'Message your designer', onPressed: _openChat)
                    : _close('Close'),
              ),
              (_, _, final Object e?) => _state(
                Icons.wifi_off_rounded,
                userMessage(e),
                null,
                PrimaryButton(label: 'Try again', onPressed: _begin),
              ),
              (null, _, _) => [
                const SizedBox(height: 40),
                const Center(child: CircularProgressIndicator(color: terra)),
                const SizedBox(height: 40),
              ],
              ('ACCEPTED', _, _) => _state(
                Icons.check_circle_rounded,
                '${r!.designerName ?? 'A designer'}${r.studioName == null ? '' : ' from ${r.studioName}'} picked up.',
                "They'll call you shortly. Chat with them any time from My Designs.",
                PrimaryButton(label: 'Open chat', onPressed: _openChat),
                color: good,
              ),
              ('ESCALATED', _, _) => _state(
                Icons.schedule_rounded,
                'All our designers are busy.',
                "We've let every studio know. A designer will reach out soon.",
                _close('Done'),
              ),
              _ => _ringing(r!),
            },
          ),
        ),
      ),
    );
  }

  Widget _close(String label) => PrimaryButton(label: label, onPressed: () => Navigator.pop(context));

  List<Widget> _state(IconData icon, String title, String? body, Widget action, {Color color = terra}) => [
    Icon(icon, size: 44, color: color),
    const SizedBox(height: 14),
    Semantics(liveRegion: true, child: Text(title, textAlign: TextAlign.center, style: display(21, height: 1.25))),
    if (body != null) ...[
      const SizedBox(height: 8),
      Text(body, textAlign: TextAlign.center, style: bodyText(14)),
    ],
    const SizedBox(height: 22),
    action,
  ];

  List<Widget> _ringing(LiveConnect r) {
    final left = r.expiresAt?.difference(DateTime.now());
    final secs = left == null || left.isNegative ? 0 : left.inSeconds;
    return [
      const SizedBox(height: 8),
      const Center(child: _Ripple()),
      const SizedBox(height: 20),
      Semantics(
        liveRegion: true,
        child: Text(
          r.live > 0
              ? 'Ringing ${r.live} ${r.live == 1 ? 'designer' : 'designers'} near you…'
              : 'Finding an available designer…',
          textAlign: TextAlign.center,
          style: display(21, height: 1.25),
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'The first designer to pick up takes your project and calls you.',
        textAlign: TextAlign.center,
        style: bodyText(14),
      ),
      const SizedBox(height: 14),
      Center(
        child: Text(
          '${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}',
          style: display(18, color: terraDeep).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ),
      const SizedBox(height: 18),
      OutlineButton(label: 'Close', onPressed: () => Navigator.pop(context)),
      const SizedBox(height: 8),
      Text(
        "Closing won't cancel: we'll still connect you.",
        textAlign: TextAlign.center,
        style: bodyText(12, color: inkFaint),
      ),
    ];
  }
}

class _Ripple extends StatefulWidget {
  const _Ripple();
  @override
  State<_Ripple> createState() => _RippleState();
}

class _RippleState extends State<_Ripple> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 96,
    height: 96,
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, child) => Stack(alignment: Alignment.center, children: [
        Container(
          width: 56 + 40 * _c.value,
          height: 56 + 40 * _c.value,
          decoration: BoxDecoration(shape: BoxShape.circle, color: terra.withValues(alpha: 0.25 * (1 - _c.value))),
        ),
        child!,
      ]),
      child: Container(
        width: 56,
        height: 56,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: terra),
        child: const Icon(Icons.phone_in_talk_rounded, color: Colors.white, size: 26),
      ),
    ),
  );
}

/// "Pick a designer" (§3B): online designers first, connect directly.
class LiveDesignersScreen extends StatefulWidget {
  final Future<List<PublicDesigner>> Function({String? q})? load;
  final Future<void> Function(int designerId)? connect;
  const LiveDesignersScreen({super.key, this.load, this.connect});
  @override
  State<LiveDesignersScreen> createState() => _LiveDesignersScreenState();
}

class _LiveDesignersScreenState extends State<LiveDesignersScreen> {
  final _search = TextEditingController();
  late Future<List<PublicDesigner>> _future = _load();
  int? _connecting;

  Future<List<PublicDesigner>> _load([String? q]) => (widget.load ?? Api.liveDesigners)(q: q);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _connect(PublicDesigner d) async {
    setState(() { _connecting = d.id; });
    final nav = Navigator.of(context);
    final connected = await connectWithDesigner(context, d, connect: widget.connect);
    if (connected) nav.pop();
    if (mounted) setState(() { _connecting = null; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Live designers')),
    body: RefreshIndicator(
      color: terra,
      onRefresh: () async {
        final f = _load(_search.text.trim());
        setState(() { _future = f; });
        try {
          await f;
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          SectionCard(
            tinted: true,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Talk to a designer now', style: display(19)),
              const SizedBox(height: 6),
              Text('We ring every designer online near you. The first to pick up calls you.', style: bodyText(13.5)),
              const SizedBox(height: 14),
              PrimaryButton(
                label: 'Ring designers',
                icon: Icons.phone_in_talk_outlined,
                onPressed: () => ringDesigners(context),
              ),
            ]),
          ),
          const SizedBox(height: 22),
          const MicroLabel('Or pick a designer'),
          const SizedBox(height: 10),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onSubmitted: (q) => setState(() { _future = _load(q.trim()); }),
            decoration: const InputDecoration(
              hintText: 'Kitchen, Bengaluru, warm minimal…',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 14),
          FutureBuilder<List<PublicDesigner>>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(padding: EdgeInsets.all(32), child: LoadingView());
              }
              if (snap.hasError) {
                return ErrorView(userMessage(snap.error),
                    onRetry: () => setState(() { _future = _load(_search.text.trim()); }));
              }
              final list = snap.data!;
              if (list.isEmpty) {
                return const EmptyState(
                  icon: Icons.person_search_outlined,
                  title: 'No designers found',
                  message: 'Try another search, or ring everyone online.',
                );
              }
              return Column(children: [
                for (final d in list)
                  _DesignerTile(
                    d,
                    busy: _connecting == d.id,
                    onConnect: _connecting == null ? () => _connect(d) : null,
                    onOpen: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => DesignerScreen(designer: d))),
                  ),
              ]);
            },
          ),
        ],
      ),
    ),
  );
}

class _DesignerTile extends StatelessWidget {
  final PublicDesigner d;
  final bool busy;
  final VoidCallback? onConnect;
  final VoidCallback onOpen;
  const _DesignerTile(this.d, {required this.busy, required this.onConnect, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final meta = [d.title, d.companyName, d.city].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SectionCard(
        onTap: onOpen,
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Stack(clipBehavior: Clip.none, children: [
            d.avatarUrl == null
                ? InitialsAvatar(d.name, radius: 24)
                : ClipOval(child: SizedBox(width: 48, height: 48, child: netImage(d.avatarUrl))),
            if (d.online)
              Positioned(
                right: -1,
                bottom: -1,
                child: Semantics(
                  label: 'Online now',
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: good,
                      shape: BoxShape.circle,
                      border: Border.all(color: surface, width: 2),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(16)),
              if (meta.isNotEmpty)
                Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: bodyText(12.5)),
              if (d.online)
                Text('Online now', style: bodyText(12, color: good, weight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onConnect,
            style: FilledButton.styleFrom(
              backgroundColor: terraDeep,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: busy
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Connect'),
          ),
        ]),
      ),
    );
  }
}

/// Today's direct Connect, shared by the live list and (on servers without
/// the shortlist flow) the designer profile. True once the project has moved.
Future<bool> connectWithDesigner(
  BuildContext context,
  PublicDesigner d, {
  Future<void> Function(int designerId)? connect,
}) async {
  if (Api.selectedLeadId.value == null) {
    await needsProject(context);
    return false;
  }
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Connect with ${d.name}?'),
      content: Text(
        'Your project goes to ${d.companyName ?? 'their studio'} and ${d.name} becomes your designer. '
        "This can't be moved to another studio later.",
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Connect')),
      ],
    ),
  );
  if (ok != true) return false;
  try {
    await (connect ?? Api.connectDesigner)(d.id);
    _projectAssigned();
    messenger.showSnackBar(SnackBar(content: Text("You're connected with ${d.name}. They'll be in touch shortly.")));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(userMessage(e))));
    return false;
  }
}

/// Book a free consultation (§1) — for customers without a project; it
/// creates an enquiry the platform routes to a studio.
class ConsultationScreen extends StatefulWidget {
  final Future<String> Function(Map<String, dynamic> enquiry)? submit;
  final User? user;
  const ConsultationScreen({super.key, this.submit, this.user});
  @override
  State<ConsultationScreen> createState() => _ConsultationScreenState();
}

class _ConsultationScreenState extends State<ConsultationScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  String? _city;
  String? _propertyType;
  String? _budget;
  bool _busy = false;
  String? _done;
  String? _error;

  /// 400 `fieldErrors` from the server, shown under each input until edited.
  Map<String, String> _serverErrors = const {};

  String? _check(String field, String? local) => _serverErrors[field] ?? local;

  void _edited(String field) {
    if (_serverErrors.containsKey(field)) _serverErrors = {..._serverErrors}..remove(field);
  }

  @override
  void initState() {
    super.initState();
    final user = widget.user;
    if (user != null) {
      _prefill(user);
    } else if (Api.isSignedIn) {
      Api.me().then((u) {
        if (mounted) setState(() => _prefill(u));
      }, onError: (_) {});
    }
  }

  void _prefill(User u) {
    if (_name.text.isEmpty) _name.text = u.name;
    if (_phone.text.isEmpty) _phone.text = u.phone ?? '';
    if (_email.text.isEmpty) _email.text = u.email;
    if (_city == null && cities.contains(u.city)) _city = u.city;
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    _serverErrors = const {};
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await (widget.submit ?? Api.bookConsultation)({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'email': _email.text.trim(),
        'city': _city,
        'propertyType': ?_propertyType,
        'budgetBand': ?_budget,
        if (_message.text.trim().isNotEmpty) 'message': _message.text.trim(),
      });
      if (mounted) setState(() { _done = message; });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _serverErrors = e.fieldErrors;
        _busy = false;
      });
      // Fields are re-enabled first: disabled fields don't show errors.
      if (e.fieldErrors.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _form.currentState?.validate());
      }
    } catch (e) {
      if (mounted) setState(() { _error = userMessage(e); });
    } finally {
      if (mounted) setState(() { _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Free consultation')),
    body: SafeArea(
      child: _done != null ? _thanks() : _formView(),
    ),
  );

  Widget _thanks() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_circle_rounded, size: 52, color: good),
        const SizedBox(height: 16),
        Text('Request received', style: display(24), textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(_done!, style: bodyText(14.5), textAlign: TextAlign.center),
        const SizedBox(height: 26),
        PrimaryButton(label: 'Done', onPressed: () => Navigator.pop(context)),
      ]),
    ),
  );

  Widget _dropdown(String field, String label, String? value, List<OptionItem> items, ValueChanged<String?> onChanged, {bool required = false}) =>
      LabeledField(
        required ? label : '$label (optional)',
        child: DropdownButtonFormField<String>(
          icon: const Icon(Icons.expand_more_rounded, color: inkMuted),
          isExpanded: true,
          initialValue: value,
          hint: Text('Choose ${label.toLowerCase()}'),
          items: [for (final o in items) DropdownMenuItem(value: o.value, child: Text(o.label))],
          onChanged: _busy
              ? null
              : (v) {
                  _edited(field);
                  onChanged(v);
                },
          validator: (v) => _check(
            field,
            required && v == null ? 'Choose your ${label.toLowerCase()}.' : null,
          ),
        ),
      );

  Widget _formView() {
    final budgets = platformOptions['BUDGET_BAND'] ?? const <OptionItem>[];
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text('Book a free consultation', style: display(28, height: 1.15)),
          const SizedBox(height: 8),
          Text('A principal designer calls you to talk through feasibility, budget and timelines. No obligation.',
              style: bodyText(14.5)),
          const SizedBox(height: 22),
          SectionCard(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              LabeledField('Name', child: TextFormField(
                controller: _name,
                enabled: !_busy,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                onChanged: (_) => _edited('name'),
                validator: (v) => _check('name', (v ?? '').trim().isEmpty ? 'Enter your name.' : null),
              )),
              const SizedBox(height: 16),
              LabeledField('Phone', child: TextFormField(
                controller: _phone,
                enabled: !_busy,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumber],
                onChanged: (_) => _edited('phone'),
                validator: (v) {
                  final n = (v ?? '').trim().length;
                  return _check('phone', n < 7 || n > 30 ? 'Enter a valid phone number.' : null);
                },
              )),
              const SizedBox(height: 16),
              LabeledField('Email', child: TextFormField(
                controller: _email,
                enabled: !_busy,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                onChanged: (_) => _edited('email'),
                validator: (v) => _check(
                  'email',
                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : 'Enter a valid email address.',
                ),
              )),
              const SizedBox(height: 16),
              _dropdown('city', 'City', _city, [for (final c in cities) OptionItem.of(c)], (v) => setState(() { _city = v; }), required: true),
              const SizedBox(height: 16),
              _dropdown('propertyType', 'Property type', _propertyType,
                  [for (final e in propertyTypes.entries) OptionItem.labelled(e.key, e.value)],
                  (v) => setState(() { _propertyType = v; })),
              if (budgets.isNotEmpty) ...[
                const SizedBox(height: 16),
                _dropdown('budgetBand', 'Budget', _budget, budgets, (v) => setState(() { _budget = v; })),
              ],
              const SizedBox(height: 16),
              LabeledField('What do you need? (optional)', child: TextFormField(
                controller: _message,
                enabled: !_busy,
                minLines: 3,
                maxLines: 6,
                maxLength: 2000,
                onChanged: (_) => _edited('message'),
                validator: (_) => _serverErrors['message'],
                decoration: const InputDecoration(hintText: 'Full interiors, moving in March…'),
              )),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Semantics(liveRegion: true, child: Text(_error!, style: bodyText(13, color: bad))),
              ],
              const SizedBox(height: 18),
              PrimaryButton(label: 'Request a call back', busy: _busy, onPressed: _send),
            ]),
          ),
        ],
      ),
    );
  }
}
