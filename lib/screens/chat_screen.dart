import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _input = TextEditingController();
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
    _load();
    // Header only — a failure here just leaves the generic studio label.
    Api.journey().then((j) {
      if (mounted) setState(() => _designer = j.designer);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final messages = await Api.messages();
      if (!mounted) return;
      setState(() {
        _messages = messages;
        _loading = false;
      });
      // Locked threads never poll (MOBILE_APP.md §3k).
      _poll ??= Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
    } catch (e) {
      if (!mounted) return;
      final locked = e is ApiException && e.isLocked;
      setState(() {
        _loading = false;
        _locked = locked;
        _error = locked ? null : e.toString();
      });
    }
  }

  Future<void> _refresh() async {
    try {
      final messages = await Api.messages();
      if (!mounted) return;
      final last = _messages.isEmpty ? -1 : _messages.last.id;
      final incoming = messages.isEmpty ? -1 : messages.last.id;
      if (messages.length == _messages.length && last == incoming) return;
      setState(() => _messages = messages);
    } catch (_) {
      // A dropped poll is not worth interrupting the thread for.
    }
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final message = await Api.sendMessage(body);
      if (!mounted) return;
      setState(() {
        _messages = [..._messages, message];
        _sending = false;
      });
      _input.clear();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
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
                  Text(_designerName, style: display(16)),
                  const SizedBox(height: 3),
                  MicroLabel(_designer?.title ?? 'BeSpoke studio'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            // No url_launcher dependency — copy the number instead of dialling.
            onPressed: () async {
              final phone = _designer?.phone ?? '';
              final messenger = ScaffoldMessenger.of(context);
              if (phone.isEmpty) {
                messenger.showSnackBar(
                    const SnackBar(content: Text('No phone number on file yet.')));
                return;
              }
              await Clipboard.setData(ClipboardData(text: phone));
              messenger.showSnackBar(
                  SnackBar(content: Text('Number copied · $phone')));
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
                ? const EmptyState(
                    icon: Icons.lock_outline_rounded,
                    title: 'Messaging opens once a studio accepts your project',
                    message: "We're matching you now. As soon as a studio takes your "
                        'project on, you can talk to your designer right here.',
                  )
                : _error != null
                    ? ErrorView(_error!, onRetry: () {
                        setState(() {
                          _loading = true;
                          _error = null;
                        });
                        _load();
                      })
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
                                      final previous =
                                          index == 0 ? null : _messages[index - 1];
                                      return _Bubble(
                                        message: message,
                                        showSender: !message.fromCustomer &&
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
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (showSender) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 5),
              child: MicroLabel(message.senderName),
            ),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.76),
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
              child: Text(
                message.body,
                style: bodyText(14.5, color: mine ? Colors.white : ink),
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
      decoration: const BoxDecoration(color: surface, border: Border(top: hairline)),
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
                height: 44,
                width: 44,
                child: sending
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded, size: 19, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
