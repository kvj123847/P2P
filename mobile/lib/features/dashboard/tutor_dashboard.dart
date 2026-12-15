import 'package:flutter/material.dart';
import '../workspace/workspace_screen.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../content/content_upload_screen.dart';
import '../content/my_content_screen.dart';
import '../sessions/group_session_screen.dart';
import '../sessions/live_video_screen.dart';
import 'learner_dashboard.dart';
import 'main_shell.dart';

class TutorDashboard extends StatelessWidget {
  final ValueChanged<int> onTab;

  const TutorDashboard({super.key, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final upcoming = state.upcomingSessions;
    final mine = state.mySubmissions;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          DashboardHeader(
            greeting: state.name.trim().isEmpty ? 'Welcome back' : 'Hi, ${state.name}',
            subtitle: 'Ready to teach today?',
          ),
          const SizedBox(height: 18),
          const ModeToggle(),
              const WorkspaceLinks(),
          SectionHeader(
              title: 'Upcoming Sessions',
              action: 'See all',
              onAction: () => onTab(2)),
          if (upcoming.isEmpty)
            const AppCard(child: Text('No sessions scheduled yet.'))
          else
            for (final s in upcoming.take(3)) ...[
              SessionCard(
                session: s,
                onJoin: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => s.type == SessionType.group
                        ? GroupSessionScreen(session: s)
                        : LiveVideoScreen(session: s),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          const SectionHeader(title: 'Teaching'),
          PrimaryButton(
            label: 'Create a course',
            icon: Icons.add_box_rounded,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ContentUploadScreen()),
            ),
          ),
          const SizedBox(height: 24),
          SectionHeader(
            title: 'Review Status',
            action: 'See all',
            onAction: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const MyContentScreen())),
          ),
          if (mine.isEmpty)
            const AppCard(
              child: Text(
                'Submitted courses and mentor feedback will appear here.',
              ),
            )
          else
            for (final s in mine.take(3)) ...[
              SubmissionTile(submission: s),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

/// A tutor's submitted course with its mentor-review status.
class SubmissionTile extends StatefulWidget {
  final Submission submission;
  final VoidCallback? onTap;

  const SubmissionTile({super.key, required this.submission, this.onTap});

  @override
  State<SubmissionTile> createState() => _SubmissionTileState();
}

class _SubmissionTileState extends State<SubmissionTile> {
  bool _publishing = false;

  Future<void> _publish() async {
    if (_publishing) return;
    setState(() => _publishing = true);
    final error =
        await AppScope.read(context).publishSubmission(widget.submission);
    if (!mounted) return;
    setState(() => _publishing = false);
    showSnack(context, error ?? 'Course published.');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.submission;
    return AppCard(
      onTap: widget.onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                s.type == CourseType.video
                    ? Icons.play_circle_outline
                    : Icons.article_outlined,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(s.title,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              StatusChip(
                label: s.published ? 'Published' : s.status.label,
                color: s.published ? AppColors.success : s.status.color,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${s.subject} • ${s.lessonTitles.length} lessons • ${Fmt.money(s.price)} • '
            'submitted ${Fmt.ago(s.submittedAt)}',
            style:
                const TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          if (s.feedback != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: s.status.color.withAlpha(20),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text('Mentor feedback: ${s.feedback}',
                  style: const TextStyle(fontSize: 13)),
            ),
          ],
          if (s.status == ReviewStatus.approved && !s.published) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _publishing ? null : _publish,
                icon: _publishing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.publish),
                label: Text(_publishing ? 'Publishing...' : 'Publish course'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
