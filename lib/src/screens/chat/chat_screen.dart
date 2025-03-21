import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/auth_service.dart';

class ChatScreenArgs {
  ChatScreenArgs({required this.peerUid, required this.peerName});
  final String peerUid;
  final String peerName;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.args});
  static const routeName = '/chat';
  final ChatScreenArgs args;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  late final CollectionReference<Map<String, dynamic>> _messages;
  late final DocumentReference<Map<String, dynamic>> _chatDoc;

  @override
  void initState() {
    super.initState();
    final currentUid = context.read<AuthService>().currentUser!.uid;
    final chatId = _chatId(currentUid, widget.args.peerUid);
    final chats = FirebaseFirestore.instance.collection('chats');
    _chatDoc = chats.doc(chatId);
    _messages = _chatDoc.collection('messages');
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  String _chatId(String a, String b) => (a.compareTo(b) < 0) ? '${a}_$b' : '${b}_$a';

  Future<void> _send() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    final user = context.read<AuthService>().currentUser!;
    // Upsert chat metadata so it appears in chat list
    await _chatDoc.set({
      'participantIds': [user.uid, widget.args.peerUid],
      'peerNames': {
        user.uid: user.displayName ?? user.email ?? user.uid,
        widget.args.peerUid: widget.args.peerName,
      },
      'lastMessage': text,
      'lastSenderUid': user.uid,
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _messages.add({
      'text': text,
      'senderUid': user.uid,
      'sentAt': FieldValue.serverTimestamp(),
    });
    _messageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.args.peerName)),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _messages.orderBy('sentAt', descending: true).limit(50).snapshots(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                final currentUid = context.read<AuthService>().currentUser!.uid;
                return ListView.builder(
                  reverse: true,
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final d = docs[i].data();
                    final isMe = d['senderUid'] == currentUid;
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMe ? Colors.blue.shade100 : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(d['text'] ?? ''),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(hintText: 'Type a message'),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: _send,
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}

