import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import 'chat_screen.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});
  static const routeName = '/chats';

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chats'),
        actions: [
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/profile'),
            icon: const Icon(Icons.person),
          ),
          IconButton(
            onPressed: () => Navigator.pushNamed(context, '/search'),
            icon: const Icon(Icons.search),
          ),
          IconButton(
            onPressed: () => context.read<AuthService>().signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: user == null
          ? const SizedBox.shrink()
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('chats')
                  .where('participantIds', arrayContains: user.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error loading chats'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data?.docs ?? const [];
                if (docs.isEmpty) {
                  return const Center(child: Text('No chats yet'));
                }
                // Sort client-side by updatedAt desc to avoid composite index requirement
                final sorted = [...docs];
                sorted.sort((a, b) {
                  final ad = a.data();
                  final bd = b.data();
                  final at = (ad['updatedAt'] as Timestamp?);
                  final bt = (bd['updatedAt'] as Timestamp?);
                  final aMillis = at?.millisecondsSinceEpoch ?? 0;
                  final bMillis = bt?.millisecondsSinceEpoch ?? 0;
                  return bMillis.compareTo(aMillis);
                });
                return ListView.builder(
                  itemCount: sorted.length,
                  itemBuilder: (_, i) {
                    final d = sorted[i].data();
                    final peerUid = (d['participantIds'] as List).firstWhere((id) => id != user.uid) as String;
                    final peerName = (d['peerNames'] as Map?)?[peerUid] as String? ?? 'Chat';
                    final subtitle = d['lastMessage'] as String? ?? '';
                    return ListTile(
                      title: Text(peerName),
                      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () {
                        Navigator.pushNamed(
                          context,
                          ChatScreen.routeName,
                          arguments: ChatScreenArgs(peerUid: peerUid, peerName: peerName),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }
}

