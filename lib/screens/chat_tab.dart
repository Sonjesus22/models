import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:erobot_ai/services/firestore_service.dart';
import 'package:erobot_ai/widgets/glow_card.dart';

class ChatTab extends StatefulWidget {
  const ChatTab({super.key, required this.service});
  final FirestoreService service;

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  final _message = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final user = await widget.service.userStream.first;
      final email = user.data()?['email'] as String? ?? 'guest_${widget.service.uid}';
      await widget.service.sendMessage(text, email);
      _message.clear();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Message could not be sent: $error')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('AI ASSISTANT & COMMUNITY')),
        body: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: GlowCard(
                child: Row(
                  children: [
                    Icon(Icons.auto_awesome, color: Color(0xFF38BDF8)),
                    SizedBox(width: 10),
                    Expanded(child: Text('Ask about XAUUSD or gold for an EMA 60 / EMA 200 and RSI market summary.', style: TextStyle(fontSize: 12))),
                  ],
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: widget.service.chatStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) return Center(child: Text('Chat unavailable: ${snapshot.error}'));
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  final messages = snapshot.data!.docs.reversed.toList();
                  if (messages.isEmpty) return const Center(child: Text('Start the conversation.'));
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final data = messages[messages.length - 1 - index].data();
                      final isMine = data['uid'] == widget.service.uid;
                      final isAi = data['uid'] == 'AI_ASSISTANT';
                      final timestamp = data['time'];
                      final time = timestamp is Timestamp ? DateFormat('HH:mm').format(timestamp.toDate()) : '';
                      return Align(
                        alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                          margin: const EdgeInsets.symmetric(vertical: 5),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isAi
                                ? const Color(0x2238BDF8)
                                : isMine
                                    ? Theme.of(context).colorScheme.primary.withValues(alpha: .18)
                                    : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: isAi ? const Color(0x5538BDF8) : Theme.of(context).dividerColor.withValues(alpha: .15)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(isAi ? 'E.ROBOT AI ASSISTANT' : (data['email'] as String? ?? 'Guest'),
                                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF38BDF8))),
                              const SizedBox(height: 4),
                              Text(data['text'] as String? ?? ''),
                              if (time.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Align(alignment: Alignment.centerRight, child: Text(time, style: const TextStyle(fontSize: 9))),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _message,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(hintText: 'Message the assistant...'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
