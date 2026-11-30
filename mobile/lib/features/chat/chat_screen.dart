import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../services/api_service.dart';

/// Chat-based doubt solving between a learner and a tutor.
/// For a real backend use WebSockets (Flask-SocketIO) or Firebase.
class ChatScreen extends StatefulWidget {
  final ChatThread thread;
  final String initialText;

  const ChatScreen({super.key, required this.thread, this.initialText = ''});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _unseen = false;
  bool _sending = false;
  bool _refreshing = false;
  String? _error;
  Timer? _replyTimer;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_unseen && _scroll.position.extentAfter < 24) {
        setState(() => _unseen = false);
      }
    });
    _controller.text = widget.initialText;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
      _replyTimer =
          Timer.periodic(const Duration(seconds: 5), (_) => _refresh());
      _scrollToEnd();
    });
  }

  @override
  void dispose() {
    _replyTimer?.cancel();
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        if (MediaQuery.disableAnimationsOf(context)) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
          return;
        }
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _refresh() async {
    if (!mounted || _refreshing) return;
    _refreshing = true;
    try {
      final count = widget.thread.messages.length;
      await AppScope.read(context).refreshMessages(widget.thread);
      if (mounted && widget.thread.messages.length > count) {
        if (!_scroll.hasClients || _scroll.position.extentAfter < 72) {
          _scrollToEnd();
        } else {
          setState(() => _unseen = true);
        }
      }
      if (mounted && _error != null) setState(() => _error = null);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (_sending || text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await AppScope.read(context).sendMessage(widget.thread, text);
      if (!mounted) return;
      _controller.clear();
      await _refresh();
      _scrollToEnd();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context); // rebuild when messages change
    final t = widget.thread;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            InitialsAvatar(
                name: t.name, color: t.color, radius: 20, online: t.online),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: const TextStyle(fontSize: 16)),
                  Text(
                    t.subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: t.online
                          ? AppColors.success
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_error != null)
            TextButton(onPressed: _refresh, child: Text('$_error ? Retry')),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.all(16),
              itemCount: t.messages.length,
              itemBuilder: (_, i) {
                return MessageBubble(message: t.messages[i]);
              },
            ),
          ),
          if (_unseen)
            TextButton.icon(
                onPressed: _scrollToEnd,
                icon: const Icon(Icons.arrow_downward),
                label: const Text('New messages')),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              color: Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Type your doubt…',
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Send message',
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const MessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final me = message.isMe;
    return Align(
      alignment: me ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: me ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(me ? 16 : 4),
            bottomRight: Radius.circular(me ? 4 : 16),
          ),
          border: me ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (message.attachmentName != null)
              Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: me ? Colors.white.withAlpha(40) : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      message.attachmentName!.endsWith('.pdf')
                          ? Icons.picture_as_pdf
                          : Icons.image,
                      color: me ? Colors.white : AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(message.attachmentName!,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: me ? Colors.white : AppColors.textPrimary,
                              fontSize: 13)),
                    ),
                  ],
                ),
              ),
            if (message.text.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Text(
                  message.text,
                  style: TextStyle(
                      color: me ? Colors.white : AppColors.textPrimary),
                ),
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  Fmt.time(message.time),
                  style: TextStyle(
                      fontSize: 10,
                      color: me ? Colors.white70 : AppColors.textSecondary),
                ),
                if (me) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all, size: 14, color: Colors.white70),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
