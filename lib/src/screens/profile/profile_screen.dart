// import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/auth_service.dart';
import '../../services/user_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  static const routeName = '/profile';

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _statusController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _statusController.dispose();
    super.dispose();
  }

  Future<void> _pickAndUploadAvatar() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1024);
    if (image == null) return;
    setState(() => _saving = true);
    try {
      final user = FirebaseAuth.instance.currentUser!;
      final storageRef = FirebaseStorage.instance.ref().child('profiles').child(user.uid).child('avatar.jpg');
      final bytes = await image.readAsBytes();
      final task = await storageRef.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      final url = await task.ref.getDownloadURL();
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update({'photoURL': url});
    } catch (e) {
      setState(() => _error = 'Failed to upload image: $e');
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _saveStatus() async {
    setState(() => _saving = true);
    try {
      final uid = FirebaseAuth.instance.currentUser!.uid;
      await UserService(FirebaseFirestore.instance).updateStatus(uid: uid, status: _statusController.text.trim());
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _changeEmail() async {
    final controller = TextEditingController();
    if (!mounted) return;
    final email = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Change email'),
        content: TextField(controller: controller, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(hintText: 'new@email.com')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Send verification')),
        ],
      ),
    );
    if (email == null || email.isEmpty) return;
    setState(() => _saving = true);
    try {
      await UserService(FirebaseFirestore.instance).changeEmailWithVerification(email: email);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification sent to new email.')));
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _changePhone() async {
    final controller = TextEditingController();
    final codeController = TextEditingController();
    String? verificationId;
    if (!mounted) return;
    final phone = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Change phone'),
        content: TextField(controller: controller, keyboardType: TextInputType.phone, decoration: const InputDecoration(hintText: '+8801...')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              try {
                verificationId = await AuthService().startPhoneNumberVerification(phoneNumber: controller.text.trim());
                if (context.mounted) Navigator.pop(context, controller.text.trim());
              } catch (e) {
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Send code'),
          ),
        ],
      ),
    );
    if (phone == null || verificationId == null) return;

    if (!mounted) return;
    final code = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Enter SMS code'),
        content: TextField(controller: codeController, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: '123456')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, codeController.text.trim()), child: const Text('Verify')),
        ],
      ),
    );
    if (code == null || code.isEmpty) return;

    setState(() => _saving = true);
    try {
      final credential = PhoneAuthProvider.credential(verificationId: verificationId!, smsCode: code);
      await UserService(FirebaseFirestore.instance).changePhoneNumber(credential: credential);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _changeUsername() async {
    final controller = TextEditingController();
    final newUsername = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Change username'),
        content: TextField(controller: controller, decoration: const InputDecoration(hintText: 'new_username')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (newUsername == null || newUsername.isEmpty) return;
    setState(() => _saving = true);
    try {
      await UserService(FirebaseFirestore.instance).changeUsername(uid: FirebaseAuth.instance.currentUser!.uid, newUsername: newUsername);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(user!.uid).snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? {};
          _statusController.text = data['status'] as String? ?? '';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
              Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundImage: (data['photoURL'] as String?) != null ? NetworkImage(data['photoURL'] as String) : null,
                      child: (data['photoURL'] as String?) == null ? const Icon(Icons.person, size: 40) : null,
                    ),
                    TextButton(onPressed: _saving ? null : _pickAndUploadAvatar, child: const Text('Change image')),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _statusController,
                maxLength: 120,
                decoration: const InputDecoration(labelText: 'Status'),
              ),
              ElevatedButton(onPressed: _saving ? null : _saveStatus, child: const Text('Save status')),
              const Divider(),
              ListTile(title: const Text('Email'), subtitle: Text(user.email ?? '-'), trailing: TextButton(onPressed: _saving ? null : _changeEmail, child: const Text('Change'))),
              ListTile(title: const Text('Phone'), subtitle: Text(user.phoneNumber ?? '-'), trailing: TextButton(onPressed: _saving ? null : _changePhone, child: const Text('Change'))),
              ListTile(title: const Text('Username'), subtitle: Text((data['username'] as String?) ?? '-'), trailing: TextButton(onPressed: _saving ? null : _changeUsername, child: const Text('Change'))),
            ],
          );
        },
      ),
    );
  }
}


