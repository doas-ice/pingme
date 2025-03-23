import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  AuthService();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserCredential> signInWithEmailPassword({required String email, required String password}) async {
    final credential = await _auth.signInWithEmailAndPassword(email: email, password: password);
    if (credential.user != null) {
      await _ensureUserDoc(credential.user!);
      await _setOnlineStatus(true);
    }
    notifyListeners();
    return credential;
  }

  Future<UserCredential> registerWithEmailPassword({required String email, required String password}) async {
    final credential = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    await _ensureUserDoc(credential.user!);
    // Send verification email in the background. The app does not block on this.
    try {
      await credential.user!.sendEmailVerification();
    } catch (_) {}
    await _setOnlineStatus(true);
    notifyListeners();
    return credential;
  }

  // Phone auth
  Future<String> startPhoneNumberVerification({required String phoneNumber, int? forceResendingToken}) async {
    final completer = Completer<String>();
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      forceResendingToken: forceResendingToken,
      verificationCompleted: (PhoneAuthCredential credential) async {
        try {
          final cred = await _auth.signInWithCredential(credential);
          await _ensureUserDoc(cred.user!);
          await _setOnlineStatus(true);
          notifyListeners();
        } catch (_) {
          // Ignore; manual code entry will handle failures
        }
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) completer.completeError(e);
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!completer.isCompleted) completer.complete(verificationId);
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        if (!completer.isCompleted) completer.complete(verificationId);
      },
    );
    return completer.future;
  }

  Future<UserCredential> signInWithSmsCode({required String verificationId, required String smsCode}) async {
    final credential = PhoneAuthProvider.credential(verificationId: verificationId, smsCode: smsCode);
    final userCred = await _auth.signInWithCredential(credential);
    await _ensureUserDoc(userCred.user!);
    await _setOnlineStatus(true);
    notifyListeners();
    return userCred;
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> signOut() async {
    await _setOnlineStatus(false);
    await _auth.signOut();
    notifyListeners();
  }

  Future<void> _ensureUserDoc(User user) async {
    final ref = _db.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'uid': user.uid,
        'email': user.email,
        'phoneNumber': user.phoneNumber,
        'createdAt': FieldValue.serverTimestamp(),
        'username': null,
        'displayName': user.displayName,
        'photoURL': user.photoURL,
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> _setOnlineStatus(bool isOnline) async {
    final user = _auth.currentUser;
    if (user == null) return;
    
    await _db.collection('users').doc(user.uid).update({
      'isOnline': isOnline,
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  Future<bool> isUsernameSet() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final snap = await _db.collection('users').doc(user.uid).get();
    return (snap.data()?['username'] as String?)?.isNotEmpty == true;
  }

  Future<bool> isUsernameAvailable(String username) async {
    final query = await _db.collection('usernames').doc(username.toLowerCase()).get();
    return !query.exists;
  }

  Future<void> setUsername(String username) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not signed in');
    final normalized = username.trim().toLowerCase();
    final usernameRef = _db.collection('usernames').doc(normalized);
    final userRef = _db.collection('users').doc(user.uid);
    await _db.runTransaction((txn) async {
      final nameDoc = await txn.get(usernameRef);
      if (nameDoc.exists) {
        throw Exception('Username already taken');
      }
      txn.set(usernameRef, {'uid': user.uid});
      txn.update(userRef, {'username': normalized});
    });
  }
}

