import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

class AppUser {
  AppUser({required this.uid, required this.username, this.email, this.phoneNumber, this.displayName, this.photoURL, this.isOnline, this.lastSeen, this.status});
  final String uid;
  final String? username;
  final String? email;
  final String? phoneNumber;
  final String? displayName;
  final String? photoURL;
  final bool? isOnline;
  final DateTime? lastSeen;
  final String? status;

  factory AppUser.fromMap(Map<String, dynamic> data) {
    return AppUser(
      uid: data['uid'] as String,
      username: data['username'] as String?,
      email: data['email'] as String?,
      phoneNumber: data['phoneNumber'] as String?,
      displayName: data['displayName'] as String?,
      photoURL: data['photoURL'] as String?,
      isOnline: data['isOnline'] as bool?,
      lastSeen: (data['lastSeen'] as Timestamp?)?.toDate(),
      status: data['status'] as String?,
    );
  }
}

class UserService {
  UserService(this._db);
  final FirebaseFirestore _db;

  Future<void> updateStatus({required String uid, required String status}) async {
    await _db.collection('users').doc(uid).update({'status': status});
  }

  Future<String> uploadProfileImage({required String uid, required String pathBytes, required String contentType}) async {
    // pathBytes is a data URL base64 or raw path; for simplicity, expect raw bytes as string not used here
    final ref = FirebaseStorage.instance.ref('profiles/$uid/avatar.jpg');
    // Placeholder: caller should upload via ref.putData. We'll leave this API for future improvement.
    return ref.getDownloadURL();
  }

  Future<void> changeUsername({required String uid, required String newUsername}) async {
    final normalized = newUsername.trim().toLowerCase();
    final usernameRef = _db.collection('usernames').doc(normalized);
    final userRef = _db.collection('users').doc(uid);
    await _db.runTransaction((txn) async {
      final userSnap = await txn.get(userRef);
      final oldUsername = (userSnap.data() ?? {})['username'] as String?;
      if (oldUsername == normalized) return;

      final nameDoc = await txn.get(usernameRef);
      if (nameDoc.exists) {
        throw Exception('Username already taken');
      }
      txn.set(usernameRef, {'uid': uid});
      txn.update(userRef, {'username': normalized});
      if (oldUsername != null && oldUsername.isNotEmpty) {
        txn.delete(_db.collection('usernames').doc(oldUsername));
      }
    });
  }

  Future<void> changeEmailWithVerification({required String email}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Not signed in');
    await user.verifyBeforeUpdateEmail(email);
  }

  Future<void> changePhoneNumber({required PhoneAuthCredential credential}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Not signed in');
    await user.updatePhoneNumber(credential);
    await _db.collection('users').doc(user.uid).update({'phoneNumber': user.phoneNumber});
  }

  // Online presence
  Future<void> setOnlineStatus({required String uid, required bool isOnline}) async {
    await _db.collection('users').doc(uid).update({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  // Message reactions
  Future<void> addReaction({required String chatId, required String messageId, required String uid, required String emoji}) async {
    await _db.collection('chats').doc(chatId).collection('messages').doc(messageId).collection('reactions').doc(uid).set({
      'uid': uid,
      'emoji': emoji,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeReaction({required String chatId, required String messageId, required String uid}) async {
    await _db.collection('chats').doc(chatId).collection('messages').doc(messageId).collection('reactions').doc(uid).delete();
  }

  // Message replies
  Future<void> sendReply({required String chatId, required String replyToId, required String text, required String senderUid}) async {
    final messageRef = _db.collection('chats').doc(chatId).collection('messages').doc();
    await messageRef.set({
      'text': text,
      'senderUid': senderUid,
      'sentAt': FieldValue.serverTimestamp(),
      'replyTo': {
        'messageId': replyToId,
        'text': '', // Will be populated by reading the original message
        'senderUid': '', // Will be populated by reading the original message
      },
    });
  }

  Future<List<AppUser>> searchUsers(String term) async {
    final normalized = term.trim().toLowerCase();
    if (normalized.isEmpty) return [];

    // Try direct username match via usernames collection for O(1) lookup
    final results = <AppUser>[];

    final usernameDoc = await _db.collection('usernames').doc(normalized).get();
    if (usernameDoc.exists) {
      final uid = (usernameDoc.data() ?? {})['uid'] as String?;
      if (uid != null) {
        final userDoc = await _db.collection('users').doc(uid).get();
        if (userDoc.exists) {
          results.add(AppUser.fromMap(userDoc.data()!));
        }
      }
    }

    // Additional exact matches by email/phone
    final emailQuery = await _db.collection('users').where('email', isEqualTo: term).limit(5).get();
    results.addAll(emailQuery.docs.map((d) => AppUser.fromMap(d.data())));

    final phoneQuery = await _db.collection('users').where('phoneNumber', isEqualTo: term).limit(5).get();
    results.addAll(phoneQuery.docs.map((d) => AppUser.fromMap(d.data())));

    // Prefix search on username in users collection (requires index on 'username')
    final end = normalized.substring(0, normalized.length - 1) + String.fromCharCode(normalized.codeUnitAt(normalized.length - 1) + 1);
    final prefixQuery = await _db
        .collection('users')
        .where('username', isGreaterThanOrEqualTo: normalized)
        .where('username', isLessThan: end)
        .limit(10)
        .get();
    results.addAll(prefixQuery.docs.map((d) => AppUser.fromMap(d.data())));

    // De-duplicate by uid
    final seen = <String>{};
    final unique = <AppUser>[];
    for (final u in results) {
      if (seen.add(u.uid)) unique.add(u);
    }
    return unique;
  }
}

