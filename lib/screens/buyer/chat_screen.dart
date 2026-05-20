import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../models/models.dart';
import '../../providers/app_provider.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  final ServiceProvider provider;
  /// Pass a bookingId to load/send Supabase messages for that booking.
  final String? bookingId;

  const ChatScreen({super.key, required this.provider, this.bookingId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_Msg>[];
  bool _sending = false;
  StreamSubscription? _sub;

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _subscribeRealtime();
    // Seed with a greeting from provider so chat doesn't look empty
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_messages.isEmpty) {
        setState(() => _messages.add(_Msg(
          text: 'Hello! I received your inquiry. How can I help you today?',
          isMe: false,
          time: DateTime.now().subtract(const Duration(minutes: 2)),
        )));
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadHistory() async {
    if (widget.bookingId == null) return;
    if (!SupabaseService.isConfigured || !SupabaseService.isLoggedIn) return;
    try {
      final rows = await SupabaseService.getMessages(widget.bookingId!);
      if (!mounted) return;
      final myId = SupabaseService.currentUser?.id ?? '';
      setState(() {
        _messages.addAll(rows.map((r) => _Msg(
          text: r['message'] as String? ?? '',
          isMe: r['sender_id'] == myId,
          time: DateTime.tryParse(r['created_at'] as String? ?? '') ?? DateTime.now(),
        )));
      });
      _scrollToBottom();
    } catch (_) {}
  }

  void _subscribeRealtime() {
    if (widget.bookingId == null) return;
    if (!SupabaseService.isConfigured || !SupabaseService.isLoggedIn) return;
    SupabaseService.subscribeToMessages(widget.bookingId!, (row) {
      if (!mounted) return;
      final myId = SupabaseService.currentUser?.id ?? '';
      final isMe = row['sender_id'] == myId;
      if (isMe) return; // already added locally on send
      setState(() => _messages.add(_Msg(
        text: row['message'] as String? ?? '',
        isMe: false,
        time: DateTime.tryParse(row['created_at'] as String? ?? '') ?? DateTime.now(),
      )));
      _scrollToBottom();
    });
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    _ctrl.clear();
    setState(() {
      _sending = true;
      _messages.add(_Msg(text: text, isMe: true, time: DateTime.now()));
    });
    _scrollToBottom();

    // Save to Supabase if booking context available
    if (widget.bookingId != null &&
        SupabaseService.isConfigured &&
        SupabaseService.isLoggedIn) {
      final name = context.read<AppProvider>().userName;
      SupabaseService.sendMessage(
        bookingId: widget.bookingId!,
        message: text,
        senderName: name,
      ).catchError((_) {});
    }

    // Simulate provider reply after 2s (only when no real Supabase)
    if (widget.bookingId == null || !SupabaseService.isLoggedIn) {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      setState(() => _messages.add(_Msg(
        text: _autoReply(text),
        isMe: false,
        time: DateTime.now(),
      )));
      _scrollToBottom();
    }

    if (mounted) setState(() => _sending = false);
  }

  String _autoReply(String msg) {
    final t = msg.toLowerCase();
    if (t.contains('price') || t.contains('cost') || t.contains('rate')) {
      return 'My rate is ${widget.provider.formattedRate}. For your job I can give a more accurate quote after visiting.';
    }
    if (t.contains('when') || t.contains('time') || t.contains('available')) {
      return 'I am available tomorrow from 9AM–5PM. Does that work for you?';
    }
    if (t.contains('thank')) {
      return 'You\'re welcome! Let me know if you need anything else.';
    }
    return 'Sure! I\'ll look into that and get back to you shortly. Is there anything else you\'d like to know?';
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          Stack(children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: widget.provider.avatarColor,
              child: Text(widget.provider.initials,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 11)),
            ),
            Positioned(
              bottom: 0, right: 0,
              child: Container(
                width: 10, height: 10,
                decoration: BoxDecoration(
                  color: widget.provider.isOnline ? AppColors.online : AppColors.offline,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
          ]),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.provider.name,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            Text(
              widget.provider.isOnline ? 'Online' : 'Offline',
              style: TextStyle(
                fontSize: 11,
                color: widget.provider.isOnline ? AppColors.online : AppColors.textLight,
              ),
            ),
          ]),
        ]),
        actions: [
          IconButton(
            icon: const Icon(Icons.call_outlined),
            onPressed: () => launchUrl(Uri.parse('tel:03001234567')),
            tooltip: 'Call Provider',
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(children: [
        // Provider info bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: AppColors.primary.withValues(alpha: 0.06),
          child: Row(children: [
            const Icon(Icons.info_outline, size: 14, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '${widget.provider.categoryName} · ${widget.provider.formattedRate} · ⭐ ${widget.provider.rating}',
                style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w500),
              ),
            ),
          ]),
        ),
        // Messages list
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            itemCount: _messages.length,
            itemBuilder: (_, i) => _BubbleTile(msg: _messages[i]),
          ),
        ),
        // Typing indicator
        if (_sending)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 20, bottom: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                CircleAvatar(radius: 10, backgroundColor: widget.provider.avatarColor,
                    child: Text(widget.provider.initials[0],
                        style: const TextStyle(color: Colors.white, fontSize: 8))),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: const Text('...', style: TextStyle(fontSize: 16, color: AppColors.textSecondary)),
                ),
              ]),
            ),
          ),
        // Input bar
        Container(
          padding: EdgeInsets.fromLTRB(12, 8, 12, MediaQuery.of(context).padding.bottom + 8),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _ctrl,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) => _send(),
                decoration: InputDecoration(
                  hintText: 'Type a message...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _send,
              child: Container(
                width: 44, height: 44,
                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ─── Message bubble ───────────────────────────────────────────────────────────

class _Msg {
  final String text;
  final bool isMe;
  final DateTime time;
  _Msg({required this.text, required this.isMe, required this.time});
}

class _BubbleTile extends StatelessWidget {
  final _Msg msg;
  const _BubbleTile({required this.msg});

  @override
  Widget build(BuildContext context) {
    final t = msg.time;
    final timeStr = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: msg.isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        decoration: BoxDecoration(
          color: msg.isMe ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.isMe ? 16 : 4),
            bottomRight: Radius.circular(msg.isMe ? 4 : 16),
          ),
          border: msg.isMe ? null : Border.all(color: AppColors.divider),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(msg.text,
              style: TextStyle(
                fontSize: 14,
                color: msg.isMe ? Colors.white : AppColors.textPrimary,
                height: 1.4,
              )),
          const SizedBox(height: 4),
          Text(timeStr,
              style: TextStyle(
                fontSize: 10,
                color: msg.isMe ? Colors.white.withValues(alpha: 0.7) : AppColors.textLight,
              )),
        ]),
      ),
    );
  }
}
