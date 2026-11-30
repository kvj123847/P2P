import 'package:flutter/material.dart';

import '../../core/widgets/common_widgets.dart';

class TutorEarningsScreen extends StatelessWidget {
  const TutorEarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Earnings')),
      body: const EmptyState(
        icon: Icons.account_balance_outlined,
        title: 'Earnings are not available yet',
        message:
            'This pilot does not process paid sessions or payouts. No balance or earnings are being recorded.',
      ),
    );
  }
}
