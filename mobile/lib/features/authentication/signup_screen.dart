import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../state/app_state.dart';
import '../onboarding/welcome_tour.dart';
import '../../models/models.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  static const _role = UserRole.learner;
  AgeTier? _tier;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _agreed = false;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_agreed) {
      showSnack(context, 'Please accept the Terms & Community Guidelines');
      return;
    }
    setState(() => _loading = true);
    const selectedRole = _role;
    final error = await AppScope.read(context).signUp(
      fullName: _name.text,
      emailAddress: _email.text.trim(),
      ageTier: _tier!,
      selectedRole: selectedRole,
      password: _password.text,
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      showSnack(context, error);
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => WelcomeTour(role: selectedRole)),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white),
      body: SafeArea(
        child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Create your account',
                            style: TextStyle(
                                fontSize: 28, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        const Text(
                            'Find classes and share study notes with your peers.',
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 15)),
                        const SizedBox(height: 28),
                        CustomTextField(
                          controller: _name,
                          hint: 'Full name',
                          icon: Icons.person_outline,
                          validator: (v) => (v == null ||
                                  v.trim().split(RegExp(r'\s+')).length < 2)
                              ? 'Enter your first and last name'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        CustomTextField(
                          controller: _email,
                          hint: 'Email address',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) => (v == null ||
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch(v.trim()))
                              ? 'Enter a valid email'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<AgeTier>(
                            decoration: const InputDecoration(
                                labelText: 'Age group',
                                helperText:
                                    'Used to match you with peers in your age group.'),
                            value: _tier,
                            items: const [
                              DropdownMenuItem(
                                  value: AgeTier.school,
                                  child: Text('Under 18')),
                              DropdownMenuItem(
                                  value: AgeTier.college,
                                  child: Text('18 or older')),
                            ],
                            onChanged: (v) => setState(() => _tier = v),
                            validator: (v) =>
                                v == null ? 'Choose your age group' : null),
                        const SizedBox(height: 14),
                        CustomTextField(
                          controller: _password,
                          hint: 'Password',
                          autofillHints: const [AutofillHints.newPassword],
                          icon: Icons.lock_outline,
                          isPassword: true,
                          validator: (v) {
                            if (v == null || v.length < 8) {
                              return 'Use at least 8 characters';
                            }
                            if (!RegExp(r'[A-Z]').hasMatch(v)) {
                              return 'Include an uppercase letter';
                            }
                            if (!RegExp(r'[^A-Za-z0-9]').hasMatch(v)) {
                              return 'Include a special character';
                            }
                            if (!RegExp(r'\d').hasMatch(v)) {
                              return 'Include at least one number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        CustomTextField(
                          controller: _confirm,
                          hint: 'Confirm password',
                          icon: Icons.lock_outline,
                          isPassword: true,
                          validator: (v) => v != _password.text
                              ? 'Passwords do not match'
                              : null,
                        ),
                        const SizedBox(height: 10),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _agreed,
                          onChanged: (v) =>
                              setState(() => _agreed = v ?? false),
                          title: const Text(
                              'I agree to the Terms of Service and Community Guidelines',
                              style: TextStyle(fontSize: 14)),
                        ),
                        const SizedBox(height: 16),
                        PrimaryButton(
                            label: 'Create student account',
                            onPressed: _signUp,
                            loading: _loading),
                        const SizedBox(height: 20),
                        Center(
                          child: GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Text.rich(
                              TextSpan(
                                text: 'Already have an account? ',
                                children: [
                                  TextSpan(
                                    text: 'Login',
                                    style: TextStyle(
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w700),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ))),
      ),
    );
  }
}
