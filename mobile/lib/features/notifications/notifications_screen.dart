import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool loading = true;
  String? failure;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      await AppScope.read(context).refreshNotifications();
    } on ApiException catch (error) {
      if (mounted) setState(() => failure = error.message);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final items = state.notifications;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
              tooltip: 'Refresh notifications',
              onPressed: loading ? null : refresh,
              icon: const Icon(Icons.refresh)),
          if (state.unreadNotifications > 0)
            TextButton(
              onPressed: () async {
                try {
                  await state.markAllNotificationsRead();
                } on ApiException catch (error) {
                  if (context.mounted) showSnack(context, error.message);
                }
              },
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: failure != null
          ? Center(child: Text(failure!))
          : loading && items.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : items.isEmpty
                  ? const EmptyState(
                      icon: Icons.notifications_off_outlined,
                      title: 'All caught up',
                      message: 'You have no notifications.')
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        final n = items[i];
                        return AppCard(
                          color: n.read ? Colors.white : AppColors.primaryLight,
                          onTap: n.read
                              ? null
                              : () async {
                                  final error =
                                      await state.markNotificationRead(n);
                                  if (error != null && context.mounted) {
                                    showSnack(context, error);
                                  }
                                },
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              CircleAvatar(
                                backgroundColor: Colors.white,
                                child: Icon(n.icon, color: AppColors.primary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(n.title,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 2),
                                    Text(n.body,
                                        style: const TextStyle(
                                            color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(Fmt.ago(n.time),
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                        );
                      },
                    ),
    );
  }
}
