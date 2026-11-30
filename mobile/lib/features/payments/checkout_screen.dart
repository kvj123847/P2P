import 'package:flutter/material.dart';

import '../../core/widgets/common_widgets.dart';

/// Keeps paid actions from appearing successful before payment processing exists.
class CheckoutScreen extends StatelessWidget {
  final String itemTitle;
  final String itemSubtitle;
  final double amount;
  final IconData icon;
  final Future<String?> Function(String method) onPaid;
  final String successTitle;
  final String successMessage;
  final WidgetBuilder? afterSuccess;
  final String? afterSuccessLabel;

  const CheckoutScreen({
    super.key,
    required this.itemTitle,
    required this.itemSubtitle,
    required this.amount,
    required this.icon,
    required this.onPaid,
    required this.successTitle,
    required this.successMessage,
    this.afterSuccess,
    this.afterSuccessLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: const EmptyState(
        icon: Icons.lock_outline,
        title: 'Payments are not available',
        message:
            'Paid enrollments and paid sessions are disabled in this pilot. No payment will be taken.',
      ),
    );
  }
}
