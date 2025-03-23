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
                    final lastMsg = d['lastMessage'] as String? ?? '';
                    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance.collection('users').doc(peerUid).snapshots(),
                      builder: (context, userSnap) {
                        final ud = userSnap.data?.data() ?? const {};
                        final name = (ud['username'] as String?)?.isNotEmpty == true
                            ? ud['username'] as String
                            : ((ud['displayName'] as String?) ?? 'Chat');
                        final status = ud['status'] as String? ?? '';
                        final photoURL = ud['photoURL'] as String?;
                        final isOnline = ud['isOnline'] as bool? ?? false;
                        final lastSeen = (ud['lastSeen'] as Timestamp?)?.toDate();
                        
                        String getStatusText() {
                          if (isOnline) return 'Online';
                          if (lastSeen != null) {
                            final now = DateTime.now();
                            final diff = now.difference(lastSeen);
                            if (diff.inMinutes < 1) return 'Just now';
                            if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
                            if (diff.inHours < 24) return '${diff.inHours}h ago';
                            if (diff.inDays < 7) return '${diff.inDays}d ago';
                            return '${diff.inDays}d ago';
                          }
                          return 'Offline';
                        }

                        return ListTile(
                          leading: Stack(
                            children: [
                              CircleAvatar(
                                foregroundImage: (photoURL != null && photoURL.isNotEmpty) ? NetworkImage(photoURL) : null,
                                child: const Icon(Icons.person),
                              ),
                              if (isOnline)
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      color: Colors.green,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          title: Text(name),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (status.isNotEmpty) Text(status, maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(lastMsg, maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(
                                getStatusText(),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isOnline ? Colors.green : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              ChatScreen.routeName,
                              arguments: ChatScreenArgs(peerUid: peerUid, peerName: name),
                            );
                          },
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

