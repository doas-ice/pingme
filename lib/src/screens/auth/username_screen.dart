import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../chat/chat_list_screen.dart';

class UsernameScreen extends StatefulWidget {
  const UsernameScreen({super.key});
  static const routeName = '/username';

  @override
  State<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends State<UsernameScreen> {
  final _formKey = GlobalKey<FormState>();
  final _usernameController = TextEditingController();
  String? _error;
  bool _loading = false;
  bool _available = false;

  @override
  void dispose() {
    _usernameController.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final raw = _usernameController.text.trim().toLowerCase();
    final valid = RegExp(r'^[a-z0-9_]{3,20}$').hasMatch(raw);
    if (!valid) {
      setState(() => _available = false);
      return;
    }
    final ok = await context.read<AuthService>().isUsernameAvailable(raw);
    setState(() => _available = ok);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await context.read<AuthService>().setUsername(_usernameController.text.trim().toLowerCase());
      if (mounted) {
        Navigator.pushReplacementNamed(context, ChatListScreen.routeName);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose username')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pick a unique username'),
              const SizedBox(height: 12),
              TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(hintText: 'e.g. alex_123'),
                onChanged: (_) => _check(),
                validator: (v) {
                  final value = (v ?? '').trim().toLowerCase();
                  final regex = RegExp(r'^[a-z0-9_]{3,20}$');
                  if (!regex.hasMatch(value)) return '3-20 chars, lowercase, digits, underscore';
                  if (!_available) return 'Not available';
                  return null;
                },
              ),
              const SizedBox(height: 6),
              Text(_available ? 'Available' : 'Not available', style: TextStyle(color: _available ? Colors.green : Colors.red)),
              if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading ? const CircularProgressIndicator.adaptive() : const Text('Confirm'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

