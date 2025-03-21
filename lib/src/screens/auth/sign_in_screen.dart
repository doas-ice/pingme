import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../chat/chat_list_screen.dart';
import 'register_screen.dart';
import 'reset_password_screen.dart';
import 'phone_sign_in_screen.dart';
import 'username_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  static const routeName = '/sign-in';

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthService>();
      await auth.signInWithEmailPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      final hasUsername = await auth.isUsernameSet();
      if (!mounted) return;
      if (hasUsername) {
        Navigator.of(context).pushNamedAndRemoveUntil(ChatListScreen.routeName, (r) => false);
      } else {
        Navigator.of(context).pushNamedAndRemoveUntil(UsernameScreen.routeName, (r) => false);
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign in')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                validator: (v) => v != null && v.contains('@') ? null : 'Enter a valid email',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
                validator: (v) => v != null && v.length >= 6 ? null : 'Min 6 characters',
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading ? const CircularProgressIndicator.adaptive() : const Text('Sign in'),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, ResetPasswordScreen.routeName),
                child: const Text('Forgot password?'),
              ),
              TextButton(
                onPressed: () => Navigator.pushNamed(context, PhoneSignInScreen.routeName),
                child: const Text('Use phone instead'),
              ),
              TextButton(
                onPressed: () => Navigator.pushReplacementNamed(context, RegisterScreen.routeName),
                child: const Text('Create an account'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

