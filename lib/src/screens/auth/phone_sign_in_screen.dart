import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';

class PhoneSignInScreen extends StatefulWidget {
  const PhoneSignInScreen({super.key});
  static const routeName = '/phone-sign-in';

  @override
  State<PhoneSignInScreen> createState() => _PhoneSignInScreenState();
}

class _PhoneSignInScreenState extends State<PhoneSignInScreen> {
  final _phoneController = TextEditingController();
  final _codeController = TextEditingController();
  String? _verificationId;
  bool _loading = false;
  String? _error;

  String _selectedDialCode = '+880';
  static const List<Map<String, String>> _dialCodes = [
    {'code': '+880', 'name': 'Bangladesh'}, // BD
    {'code': '+91', 'name': 'India'},       // IN
    {'code': '+65', 'name': 'Singapore'},   // SG
    {'code': '+1', 'name': 'United States'}, // US
    {'code': '+44', 'name': 'United Kingdom'}, // UK
    {'code': '+61', 'name': 'Australia'},   // AU
    {'code': '+49', 'name': 'Germany'},     // DE
  ];

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() { _loading = true; _error = null; });
    try {
      final id = await context.read<AuthService>().startPhoneNumberVerification(
            phoneNumber: _composeE164(),
          );
      setState(() => _verificationId = id);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _verify() async {
    if (_verificationId == null) return;
    setState(() { _loading = true; _error = null; });
    try {
      final auth = context.read<AuthService>();
      await auth.signInWithSmsCode(
            verificationId: _verificationId!,
            smsCode: _codeController.text.trim(),
          );
      final hasUsername = await auth.isUsernameSet();
      if (!mounted) return;
      if (hasUsername) {
        Navigator.of(context).pushNamedAndRemoveUntil('/chats', (r) => false);
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil('/username', (r) => false);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in with phone')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Theme.of(context).dividerColor),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedDialCode,
                      onChanged: (v) => setState(() => _selectedDialCode = v!),
                      items: _dialCodes
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c['code']!,
                              child: Text('${c['code']}  ${c['name']}'),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone number'),
                    onSubmitted: (_) => _start(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_verificationId != null)
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'SMS code'),
                onSubmitted: (_) => _verify(),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : (_verificationId == null ? _start : _verify),
                child: _loading
                    ? const CircularProgressIndicator.adaptive()
                    : Text(_verificationId == null ? 'Send code' : 'Verify & sign in'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _composeE164() {
    final ccDigits = _selectedDialCode.replaceAll(RegExp(r'[^0-9]'), '');
    String national = _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '');
    national = national.replaceFirst(RegExp(r'^0+'), '');
    return '+$ccDigits$national';
  }
}

