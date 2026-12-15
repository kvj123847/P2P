import 'package:flutter/material.dart';

import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import 'create_session_sheet.dart';
import 'group_session_screen.dart';
import 'live_video_screen.dart';
import '../../services/api_service.dart';

/// Upcoming + past sessions (session schedule & history).
class SessionsScreen extends StatelessWidget {
  const SessionsScreen({super.key});

  void _join(BuildContext context, Session s) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => s.type == SessionType.group
            ? GroupSessionScreen(session: s)
            : LiveVideoScreen(session: s),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final upcoming = state.upcomingSessions;
    final past = state.pastSessions;
    final canTeach = state.role.canTeach;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Live Sessions'),
          actions: [
            if (canTeach)
              TextButton.icon(
                icon: const Icon(Icons.video_call),
                label: const Text('Call requests'),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const _CallRequests())),
              ),
            IconButton(
                tooltip: 'Refresh sessions',
                icon: const Icon(Icons.refresh),
                onPressed: state.loadHome),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: 'Upcoming (${upcoming.length})'),
              const Tab(text: 'History'),
            ],
          ),
        ),
        floatingActionButton: canTeach
            ? FloatingActionButton.extended(
                onPressed: () => showCreateSessionSheet(context),
                icon: const Icon(Icons.add),
                label: const Text('New session'),
              )
            : null,
        body: TabBarView(
          children: [
            upcoming.isEmpty
                ? const EmptyState(
                    icon: Icons.event_busy,
                    title: 'No upcoming sessions',
                    message: 'Find a mentor in Explore and book a session.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                    itemCount: upcoming.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => SessionCard(
                      session: upcoming[i],
                      onJoin: () => _join(context, upcoming[i]),
                    ),
                  ),
            past.isEmpty
                ? const EmptyState(
                    icon: Icons.history,
                    title: 'No past sessions',
                    message: 'Completed sessions will appear here.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: past.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => SessionCard(
                      session: past[i],
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _CallRequests extends StatefulWidget {
  const _CallRequests();
  @override
  State<_CallRequests> createState() => _CallRequestsState();
}

class _CallRequestsState extends State<_CallRequests> {
  final api = ApiClient();
  late Future<Map<String, dynamic>> requests =
      api.getCore('/workspace/call-requests');
  bool sending = false;
  void reload() =>
      setState(() => requests = api.getCore('/workspace/call-requests'));
  Future<void> invite(String id) async {
    setState(() => sending = true);
    try {
      await api.postCore('/workspace/call-requests/$id/invite');
      if (!mounted) return;
      await AppScope.read(context).loadHome();
      if (mounted) {
        showSnack(context, 'Student invited. Open Sessions to join now.');
        Navigator.pop(context);
      }
    } on ApiException catch (e) {
      if (mounted) {
        showSnack(context, e.message);
        reload();
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Course call requests'), actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Refresh requests',
              onPressed: reload),
        ]),
        body: FutureBuilder<Map<String, dynamic>>(
            future: requests,
            builder: (_, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: TextButton(
                        onPressed: reload,
                        child: const Text('Could not load requests. Retry')));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final rows = snapshot.requireData['data'] as List;
              if (rows.isEmpty) {
                return const Center(
                    child: Text('No students have requested a call.'));
              }
              return ListView(children: [
                for (final row in rows)
                  ListTile(
                      title: Text([
                        row['learner']['firstName'],
                        row['learner']['lastName']
                      ].whereType<String>().join(' ')),
                      subtitle: Text(row['course']['title']),
                      trailing: TextButton(
                          onPressed: sending ? null : () => invite(row['id']),
                          child: const Text('Invite now'))),
              ]);
            }),
      );
}
