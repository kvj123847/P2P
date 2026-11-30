import 'package:flutter/material.dart';

import '../../core/widgets/common_widgets.dart';

/// Payment UI is intentionally unavailable until real payment processing exists.
class PaymentHistoryScreen extends StatelessWidget {
  const PaymentHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wallet & Payments')),
      body: const EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Payments unavailable in this pilot',
        message:
            'No real balance or transactions are recorded. Top-ups, payments, and refunds are not available yet.',
      ),
    );
  }
}
