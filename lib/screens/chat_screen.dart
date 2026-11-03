import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    this.drawingId,
    this.loadMessages,
    this.sendMessage,
    this.loadJourney,
  });

  final int? drawingId;
  final Future<List<Message>> Function()? loadMessages;
  final Future<Message> Function(String)? sendMessage;
  final Future<Journey> Function()? loadJourney;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final _input = TextEditingController();
  final int? _leadId = Api.selectedLeadId.value;
  final int _session = Api.sessionVersion;
  final int _generation = Api.projectGeneration;
  bool _refreshing = false;
  int _revision = 0;

  bool get _current =>
      mounted &&
      _session == Api.sessionVersion &&
      _generation == Api.projectGeneration;

  Future<List<Message>> _fetchMessages() =>
      widget.loadMessages?.call() ??
      Api.messages(leadId: _leadId, drawingId: widget.drawingId);

  void _scopeChanged() {
    if (_current || !mounted) return;
    _poll?.cancel();
    setState(() {
      _loading = false;
      _error =
          'The selected project changed. Reopen its conversation to continue.';
    });
  }

  Timer? _poll;
  List<Message> _messages = const [];
  DesignerCard? _designer;
  bool _loading = true;
  bool _locked = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Api.selectedLeadId.addListener(_scopeChanged);
    Api.authenticated.addListener(_scopeChanged);
    _load();
    // Header only — a failure here just leaves the generic studio label.
    (widget.loadJourney?.call() ?? Api.journey(leadId: _leadId))
        .then((j) {
          if (_current) setState(() { _designer = j.designer; });
        })
        .catchError((_) {});
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    Api.selectedLeadId.removeListener(_scopeChanged);
    Api.authenticated.removeListener(_scopeChanged);
    _input.dispose();
    super.dispose();
  }

  // Don't poll while the app is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _poll?.cancel();
      _poll = null;
    } else if (state == AppLifecycleState.resumed &&
        !_loading && !_locked && _error == null && _current) {
      _startPoll();
      _refresh();
    }
  }

  void _startPoll() =>
      _poll ??= Timer.periodic(const Duration(seconds: 5), (_) => _refresh());

  void _retry() {
    setState(() {
      _loading = true;
      _locked = false;
      _error = null;
    });
    _load();
  }

  Future<void> _load() async {
    try {
      final messages = await _fetchMessages();
      if (!_current) {
        _scopeChanged();
        return;
      }
      setState(() {
        _messages = messages;
        _loading = false;
      });
      // Locked threads never poll (MOBILE_APP.md §3k).
      _startPoll();
    } catch (e) {
      if (!mounted) return;
      final locked = e is ApiException && e.isLocked;
      setState(() {
        _loading = false;
        _locked = locked;
        _error = locked ? null : userMessage(e);
      });
    }
  }

  Future<void> _refresh() async {
    if (!_current || _refreshing || _sending) return;
    _refreshing = true;
    final revision = _revision;
    try {
      final messages = await _fetchMessages();
      if (!_current || _sending || revision != _revision) return;
      setState(() { _messages = messages; });
    } catch (_) {
      // A dropped poll is not worth interrupting the thread for.
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _send() async {
    final draft = _input.text;
    final body = draft.trim();
    if (body.isEmpty || _sending || !_current) return;
    _revision++;
    setState(() { _sending = true; });
    try {
      final message =
          await (widget.sendMessage?.call(body) ??
              Api.sendMessage(
                body,
                leadId: _leadId,
                drawingId: widget.drawingId,
              ));
      if (!_current) {
        if (mounted) setState(() { _sending = false; });
        return;
      }
      _revision++;
      setState(() {
        _messages = [..._messages.where((m) => m.id != message.id), message];
        _sending = false;
      });
      if (_input.text == draft) _input.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() { _sending = false; });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(userMessage(e))));
    }
  }

  String get _designerName => _designer?.name ?? 'Your studio';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            InitialsAvatar(_designerName, radius: 17),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_designerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: display(16)),
                  const SizedBox(height: 3),
                  MicroLabel(
                    widget.drawingId == null
                        ? (_designer?.title ?? 'BeSpoke studio')
                        : 'Drawing discussion',
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Call $_designerName',
            onPressed: () {
              final phone = _designer?.phone ?? '';
              if (phone.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('No phone number on file yet.')),
                );
                return;
              }
              openExternal(context, telUrl(phone));
            },
            icon: const Icon(Icons.call_outlined, size: 20),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _loading
            ? const LoadingView(message: 'Opening your thread')
            : _locked
            ? EmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Messaging opens once a studio accepts your project',
                message:
                    "We're matching you now. As soon as a studio takes your "
                    'project on, you can talk to your designer right here.',
                action: TextButton(
                  onPressed: _retry,
                  child: const Text('Check again'),
                ),
              )
            : _error != null
            ? ErrorView(
                _error!,
                onRetry: _current ? _retry : null,
              )
            : Column(
                children: [
                  Expanded(
                    child: _messages.isEmpty
                        ? EmptyState(
                            icon: Icons.chat_bubble_outline_rounded,
                            title: 'Say hello',
                            message:
                                'Ask $_designerName anything — samples, timelines, '
                                'a change of heart about the kitchen.',
                          )
                        : ListView.builder(
                            reverse: true,
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                            itemCount: _messages.length,
                            itemBuilder: (context, i) {
                              final index = _messages.length - 1 - i;
                              final message = _messages[index];
                              final previous = index == 0
                                  ? null
                                  : _messages[index - 1];
                              return _Bubble(
                                message: message,
                                showSender:
                                    !message.fromCustomer &&
                                    previous?.senderId != message.senderId,
                              );
                            },
                          ),
                  ),
                  _Composer(
                    controller: _input,
                    hint: 'Message $_designerName…',
                    sending: _sending,
                    onSend: _send,
                  ),
                ],
              ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final Message message;
  final bool showSender;
  const _Bubble({required this.message, required this.showSender});

  @override
  Widget build(BuildContext context) {
    final mine = message.fromCustomer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: mine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          if (showSender) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 5),
              child: MicroLabel(message.senderName),
            ),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.76,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: mine ? terra : surface,
                border: mine ? null : Border.all(color: line),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(mine ? 16 : 4),
                  bottomRight: Radius.circular(mine ? 4 : 16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.drawingId != null) ...[
                    Text(
                      'On drawing #${message.drawingId}',
                      style: bodyText(11, color: mine ? Colors.white : terra),
                    ),
                    const SizedBox(height: 4),
                  ],
                  Text(
                    message.body,
                    style: bodyText(14.5, color: mine ? Colors.white : ink),
                  ),
                ],
              ),
            ),
          ),
          if (message.createdAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 5, left: 4, right: 4),
              child: Text(
                formatTime(message.createdAt),
                style: bodyText(11, color: inkFaint),
              ),
            ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool sending;
  final VoidCallback onSend;

  const _Composer({
    required this.controller,
    required this.hint,
    required this.sending,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: surface,
        border: Border(top: hairline),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(hintText: hint, fillColor: bg),
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: terra,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: sending ? null : onSend,
              child: SizedBox(
                height: 48,
                width: 48,
                child: sending
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        size: 19,
                        color: Colors.white,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
