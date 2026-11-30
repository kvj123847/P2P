import 'package:flutter/material.dart';

import 'role_selection_screen.dart' show OnboardingStepBar;

import '../../core/constants/app_colors.dart';
import '../../core/widgets/common_widgets.dart';

/// Keeps onboarding blocked until age verification can be performed honestly.
class AgeVerificationScreen extends StatelessWidget {
  const AgeVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Step 2 of 3')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const OnboardingStepBar(step: 2),
            const SizedBox(height: 24),
            const Text(
              'Age verification',
              style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'School and adult learning communities must stay separate. '
              'This step needs a real verification flow before registration can continue.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            const AppCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, color: AppColors.primary),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Age verification is not available in this build. '
                      'No date of birth or ID document is collected here, and '
                      'you cannot continue until verification is supported.',
                      style: TextStyle(height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            const PrimaryButton(label: 'CONTINUE', onPressed: null),
          ],
        ),
      ),
    );
  }
}
