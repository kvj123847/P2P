import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _updatingRole = false;

  Future<void> _changeRole(UserRole? role) async {
    if (role == null || _updatingRole) return;
    setState(() => _updatingRole = true);
    final error = await AppScope.read(context).setRole(role);
    if (!mounted) return;
    setState(() => _updatingRole = false);
    showSnack(context, error ?? 'Role updated to ${role.label}');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _header('Account'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                if (state.role != UserRole.mentor)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.badge_outlined),
                    title: const Text('Role'),
                    trailing: DropdownButton<UserRole>(
                      value: state.role,
                      underline: const SizedBox.shrink(),
                      items: const [
                        DropdownMenuItem(
                            value: UserRole.learner, child: Text('Learner')),
                        DropdownMenuItem(
                            value: UserRole.tutor, child: Text('Tutor')),
                        DropdownMenuItem(
                            value: UserRole.both, child: Text('Both')),
                      ],
                      onChanged: _updatingRole ? null : _changeRole,
                    ),
                  ),
                const Divider(height: 1),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Age tier'),
                  subtitle:
                      const Text('Changing tier requires re-verification'),
                  trailing: Text(state.tier.short,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _header('Notifications'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.notifications_outlined),
                  title: Text('Notification preferences'),
                  subtitle: Text(
                      'Not available in this build. No preferences are saved.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _header('Privacy & Safety'),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.visibility_outlined),
                  title: Text('Profile visibility'),
                  subtitle: Text(
                      'Visibility controls are not available in this build.'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.block),
                  title: const Text('Blocked users'),
                  subtitle:
                      const Text('Blocking is not available in this build.'),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.policy_outlined),
                  title: const Text('Community guidelines'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _showGuidelines,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _header('About'),
          const AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Learn Share Grow',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 4),
                Text('Version 1.0.0 (frontend prototype)',
                    style: TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showGuidelines() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Community guidelines'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Keep conversations respectful and focused on learning.'),
              SizedBox(height: 12),
              Text(
                  'Do not share passwords, payment details, or private documents.'),
              SizedBox(height: 12),
              Text(
                  "Meet and communicate only through the app's learning features."),
              SizedBox(height: 12),
              Text(
                  'Blocking and reporting tools are not available in this build.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _header(String t) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(t.toUpperCase(),
            style: const TextStyle(
                fontSize: 12,
                letterSpacing: 1,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700)),
      );
}
