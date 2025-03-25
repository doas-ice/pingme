import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/auth_service.dart';
import '../../services/user_service.dart';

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
  String? _replyToMessageId;
  String? _replyToText;
  String? _replyToSenderUid;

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

    final messageData = {
      'text': text,
      'senderUid': user.uid,
      'sentAt': FieldValue.serverTimestamp(),
    };

    if (_replyToMessageId != null) {
      messageData['replyTo'] = {
        'messageId': _replyToMessageId,
        'text': _replyToText ?? '',
        'senderUid': _replyToSenderUid ?? '',
      };
    }

    await _messages.add(messageData);
    _messageController.clear();
    _clearReply();
  }

  void _clearReply() {
    setState(() {
      _replyToMessageId = null;
      _replyToText = null;
      _replyToSenderUid = null;
    });
  }

  void _setReply(String messageId, String text, String senderUid) {
    setState(() {
      _replyToMessageId = messageId;
      _replyToText = text;
      _replyToSenderUid = senderUid;
    });
  }

  Future<void> _addReaction(String messageId, String emoji) async {
    final user = context.read<AuthService>().currentUser!;
    final chatId = _chatId(user.uid, widget.args.peerUid);
    await UserService(FirebaseFirestore.instance).addReaction(
      chatId: chatId,
      messageId: messageId,
      uid: user.uid,
      emoji: emoji,
    );
  }

  Future<void> _removeReaction(String messageId) async {
    final user = context.read<AuthService>().currentUser!;
    final chatId = _chatId(user.uid, widget.args.peerUid);
    await UserService(FirebaseFirestore.instance).removeReaction(
      chatId: chatId,
      messageId: messageId,
      uid: user.uid,
    );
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
                    final replyTo = d['replyTo'] as Map<String, dynamic>?;

                    String? replyBlockSenderName;
                    String? replyBlockText;
                    if (replyTo != null) {
                      final senderUid = replyTo['senderUid'] as String?;
                      replyBlockSenderName = senderUid == currentUid ? 'You' : widget.args.peerName;
                      replyBlockText = (replyTo['text'] as String?) ?? '';
                    }

                    return GestureDetector(
                      onLongPress: () => _showMessageActions(
                        docs[i].id,
                        d['text'] as String? ?? '',
                        d['senderUid'] as String? ?? '',
                      ),
                      child: Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isMe ? Colors.blue.shade100 : Colors.grey.shade300,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (replyBlockText != null && replyBlockText.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isMe ? Colors.blue.shade50 : Colors.grey.shade200,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 3,
                                        height: 28,
                                        decoration: BoxDecoration(
                                          color: isMe ? Colors.blue : Colors.grey,
                                          borderRadius: BorderRadius.circular(2),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              replyBlockSenderName ?? '',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 12,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                            Text(
                                              replyBlockText,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Text(d['text'] ?? ''),
                              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                                stream: _messages.doc(docs[i].id).collection('reactions').snapshots(),
                                builder: (context, reactionSnapshot) {
                                  if (!reactionSnapshot.hasData || reactionSnapshot.data!.docs.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  final reactions = <String, List<String>>{};
                                  for (final doc in reactionSnapshot.data!.docs) {
                                    final emoji = doc.data()['emoji'] as String? ?? '';
                                    reactions.putIfAbsent(emoji, () => []).add(doc.id);
                                  }
                                  return Wrap(
                                    spacing: 4,
                                    children: reactions.entries.map((entry) {
                                      final hasReacted = entry.value.contains(currentUid);
                                      return GestureDetector(
                                        onTap: () {
                                          if (hasReacted) {
                                            _removeReaction(docs[i].id);
                                          } else {
                                            _addReaction(docs[i].id, entry.key);
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: hasReacted ? Colors.blue.shade200 : Colors.grey.shade200,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text('${entry.key}${entry.value.length > 1 ? entry.value.length : ''}'),
                                        ),
                                      );
                                    }).toList(),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_replyToMessageId != null)
                  Container(
                    padding: const EdgeInsets.all(8),
                    color: Colors.grey.shade200,
                    child: Row(
                      children: [
                        const Icon(Icons.reply, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _replyToSenderUid == context.read<AuthService>().currentUser!.uid ? 'You' : widget.args.peerName,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                              ),
                              Text(
                                _replyToText ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 16),
                          onPressed: _clearReply,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                Row(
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
              ],
            ),
          )
        ],
      ),
    );
  }

  void _showMessageActions(String messageId, String text, String senderUid) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Message'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Wrap(
              spacing: 8,
              children: ['👍', '❤️', '😂', '😮', '😢', '😡'].map((emoji) {
                return InkWell(
                  onTap: () {
                    Navigator.pop(context);
                    _addReaction(messageId, emoji);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(emoji, style: const TextStyle(fontSize: 24)),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _setReply(messageId, text, senderUid);
                },
                child: const Text('Reply'),
              ),
            )
          ],
        ),
      ),
    );
  }
}

