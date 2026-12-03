import 'package:flutter/material.dart';
import '../../widgets/glimpse_logo.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../core/config/app_config.dart';
import '../shell/main_shell.dart';
import 'complete_profile_screen.dart';
import 'interests_screen.dart';
import 'login_screen.dart';
import 'verify_email_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) {
    final a = context.watch<AuthProvider>();
    if (!a.initialised || a.busy) return const SplashScreen();
    if (a.firebaseUser == null) return const LoginScreen();
    // Email/password accounts confirm their address first (Google accounts are verified already).
    if (AppConfig.requireEmailVerification && a.needsEmailVerification) return const VerifyEmailScreen();
    if (!a.profileChecked) return const SplashScreen();
    if (a.profileError) return const ProfileMissingScreen(); // could not load: offer retry / sign out
    if (a.profile == null) return const CompleteProfileScreen(); // first-time Google user: choose a username

    if (!a.profile!.onboarded) return const InterestsScreen();
    return const MainShell();
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const GlimpseLogo(size: 72, showWordmark: true),
          const SizedBox(height: 24),
          const CircularProgressIndicator(),
        ]),
      ),
    );
  }
}

class ProfileMissingScreen extends StatelessWidget {
  const ProfileMissingScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.person_off_outlined, size: 56),
              const SizedBox(height: 16),
              const Text('We could not load your profile.', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text('Check your connection and try again.', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                onPressed: () => context.read<AuthProvider>().retryProfile(),
                child: const Text('Try again'),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: () => context.read<AuthProvider>().signOut(), child: const Text('Sign out')),
            ]),
          ),
        ),
      );
}
