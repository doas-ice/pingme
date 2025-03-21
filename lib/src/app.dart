import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'services/auth_service.dart';
import 'screens/auth/sign_in_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/auth/username_screen.dart';
import 'screens/auth/phone_sign_in_screen.dart';
import 'screens/chat/chat_list_screen.dart';
import 'screens/chat/chat_screen.dart';
import 'screens/chat/search_screen.dart';
import 'screens/profile/profile_screen.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PingMe',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      routes: {
        SignInScreen.routeName: (_) => const SignInScreen(),
        RegisterScreen.routeName: (_) => const RegisterScreen(),
        ResetPasswordScreen.routeName: (_) => const ResetPasswordScreen(),
        UsernameScreen.routeName: (_) => const UsernameScreen(),
        PhoneSignInScreen.routeName: (_) => const PhoneSignInScreen(),
        ChatListScreen.routeName: (_) => const ChatListScreen(),
        SearchScreen.routeName: (_) => const SearchScreen(),
        ProfileScreen.routeName: (_) => const ProfileScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == ChatScreen.routeName && settings.arguments is ChatScreenArgs) {
          final args = settings.arguments! as ChatScreenArgs;
          return MaterialPageRoute(
            builder: (_) => ChatScreen(args: args),
          );
        }
        return null;
      },
      home: const _Root(),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    return StreamBuilder<User?>(
      stream: auth.authStateChanges,
      builder: (context, snapshot) {
        final user = snapshot.data;
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (user == null) {
          return const SignInScreen();
        }
        return const UsernameGate(child: ChatListScreen());
      },
    );
  }
}

class UsernameGate extends StatelessWidget {
  const UsernameGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthService>();
    return FutureBuilder<bool>(
      future: auth.isUsernameSet(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(child: Text('Error: ${snapshot.error}')),
          );
        }
        final isSet = snapshot.data ?? false;
        if (!isSet) {
          return const UsernameScreen();
        }
        return child;
      },
    );
  }
}

