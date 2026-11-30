import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../models/models.dart';
import '../dashboard/main_shell.dart';
import '../onboarding/welcome_tour.dart';
import '../mentor/mentor_dashboard.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashState();
}

class _SplashState extends State<SplashScreen> {
  bool failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => restore());
  }

  Future<void> restore() async {
    setState(() => failed = false);
    final state = AppScope.read(context);
    try {
      final signedIn = await state.restoreSession();
      if (!mounted) return;
      final page = !signedIn
          ? const LoginScreen()
          : state.welcomeTourPending
              ? WelcomeTour(role: state.role)
              : state.role == UserRole.mentor
                  ? const MentorDashboard()
                  : const MainShell();
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => page));
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> signInAgain() async {
    setState(() => failed = false);
    try {
      await AppScope.read(context).logout();
      if (!mounted) return;
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
          body: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Learn Share Grow',
            style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 16),
        if (failed) ...[
          const Text('Could not restore your session.'),
          TextButton(onPressed: restore, child: const Text('Try again')),
          OutlinedButton(
              onPressed: signInAgain, child: const Text('Sign in again'))
        ] else
          const CircularProgressIndicator(),
      ])));
}
