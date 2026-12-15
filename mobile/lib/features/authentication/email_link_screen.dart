import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import 'login_screen.dart';

class EmailLinkScreen extends StatefulWidget {
  const EmailLinkScreen({super.key, required this.uri});
  final Uri uri;
  @override
  State<EmailLinkScreen> createState() => _EmailLinkScreenState();
}

class _EmailLinkScreenState extends State<EmailLinkScreen> {
  final password = TextEditingController();
  String? message;
  bool busy = false, done = false;
  bool get reset => widget.uri.path == '/reset-password';

  Future<void> submit() async {
    final token = widget.uri.queryParameters['token'];
    if (token == null || token.isEmpty) {
      setState(() => message = 'This email link is incomplete.');
      return;
    }
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final api = ApiClient();
      if (reset) {
        await api.postCore('/auth/reset-password',
            body: {'token': token, 'password': password.text});
      } else {
        await api.getCore('/auth/verify-email', query: {'token': token});
      }
      if (mounted) {
        setState(() {
          done = true;
          message = reset ? 'Password updated.' : 'Email verified.';
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => message = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(reset ? 'Reset password' : 'Verify email')),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(24),
                    children: [
                      if (reset && !done)
                        TextField(
                            controller: password,
                            obscureText: true,
                            autofillHints: const [AutofillHints.newPassword],
                            decoration: const InputDecoration(
                                labelText: 'New password',
                                helperText:
                                    'Use 8+ characters with an uppercase letter, number and symbol.',
                                helperMaxLines: 2)),
                      if (message != null) Text(message!),
                      const SizedBox(height: 16),
                      if (!done)
                        FilledButton(
                            onPressed: busy ? null : submit,
                            child: Text(
                                reset ? 'Update password' : 'Verify email')),
                      TextButton(
                          onPressed: () => Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const LoginScreen()),
                              (_) => false),
                          child: const Text('Go to sign in')),
                    ]))),
      );
}
