import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../workspace/workspace_screen.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../content/course_details_screen.dart';
import '../content/my_learning_screen.dart';
import '../notifications/notifications_screen.dart';
import '../sessions/live_video_screen.dart';
import '../sessions/group_session_screen.dart';
import '../../core/utils/formatters.dart';
import '../tutors/tutor_profile_screen.dart';
import 'main_shell.dart';

class LearnerDashboard extends StatelessWidget {
  final ValueChanged<int> onTab;
  final void Function({String? subject, int tab}) onExplore;

  const LearnerDashboard(
      {super.key, required this.onTab, required this.onExplore});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final upcoming = state.upcomingSessions;
    final enrolled = state.enrolledCourses;
    final courses = state.visibleCourses;
    final tutors = state.visibleTutors;
    final subjects = {
      for (final t in tutors) ...t.subjects,
      for (final c in courses)
        if (c.subject.isNotEmpty) c.subject
    }.toList()
      ..sort();
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width >= 768 ? 32.0 : 20.0;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: ListView(
            padding: EdgeInsets.fromLTRB(
                horizontalPadding, 16, horizontalPadding, 24),
            children: [
              DashboardHeader(
                greeting: state.name.trim().isEmpty ? 'Welcome back' : 'Hi, ${state.name}',
                subtitle: 'Your learning today',
              ),
              const SizedBox(height: 16),
              const ModeToggle(),
              const SizedBox(height: 8),
              _FeaturedLearningPanel(onExplore: () => onExplore()),
              const WorkspaceLinks(),
              if (upcoming.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader(
                    title: 'Upcoming sessions',
                    action: 'See all',
                    onAction: () => onTab(2)),
                SessionCard(session: upcoming.first),
              ],
              const SizedBox(height: 24),
              if (state.errorMessage != null)
                AppCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(state.errorMessage!),
                      TextButton(
                          onPressed: state.loading ? null : state.loadHome,
                          child: const Text('Try again')),
                    ])),
              if (enrolled.isEmpty && !state.loading)
                AppCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('Your courses',
                          style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      const Text('Courses you enroll in will appear here.'),
                      TextButton(
                          onPressed: () => onExplore(tab: 1),
                          child: const Text('Browse courses')),
                    ])),
              if (enrolled.isNotEmpty) ...[
                SectionHeader(
                  title: 'Continue Learning',
                  action: 'See all',
                  onAction: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const MyLearningScreen())),
                ),
                SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final course in enrolled.take(6))
                            Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: CourseCard(
                                    course: course,
                                    progress: state.progressOf(course),
                                    onTap: () => _openCourse(context, course))),
                        ])),
              ],
              if (subjects.isNotEmpty) ...[
                const SizedBox(height: 24),
                const SectionHeader(title: 'Browse subjects'),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final subject in subjects.take(8))
                    ActionChip(
                        label: Text(subject),
                        onPressed: () => onExplore(
                            subject: subject,
                            tab: tutors.any((t) => t.subjects.contains(subject))
                                ? 0
                                : 1)),
                ]),
              ],
              if (courses.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader(
                    title: 'Explore courses',
                    action: 'See all',
                    onAction: () => onExplore(tab: 1)),
                SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final course in courses.take(6))
                            Padding(
                                padding: const EdgeInsets.only(right: 12),
                                child: CourseCard(
                                    course: course,
                                    onTap: () => _openCourse(context, course))),
                        ])),
              ],
              if (tutors.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader(
                    title: 'Find a mentor',
                    action: 'See all',
                    onAction: () => onExplore()),
                for (final t in tutors.take(3)) ...[
                  TutorCard(
                    tutor: t,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => TutorProfileScreen(tutor: t)),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _openCourse(BuildContext context, Course c) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CourseDetailsScreen(course: c)),
    );
  }
}

/// Greeting row + notification bell. Shared by learner and tutor dashboards.
class DashboardHeader extends StatelessWidget {
  final String greeting;
  final String subtitle;

  const DashboardHeader(
      {super.key, required this.greeting, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(greeting,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle,
                  style: const TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ),
        StatusChip(
          label: state.tier.short,
          color: state.tier == AgeTier.school
              ? const Color(0xFFF97316)
              : AppColors.primary,
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
          icon: Badge(
            isLabelVisible: state.unreadNotifications > 0,
            label: Text('${state.unreadNotifications}'),
            child: const Icon(Icons.notifications_none_rounded, size: 28),
          ),
        ),
      ],
    );
  }
}

class QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const QuickAction({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withAlpha(22),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color),
              ),
              Text(label,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeaturedLearningPanel extends StatelessWidget {
  const _FeaturedLearningPanel({required this.onExplore});
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final now = DateTime.now();
    final session = state.upcomingSessions
        .where((s) =>
            !now.isBefore(s.dateTime) &&
            now.isBefore(s.dateTime.add(Duration(minutes: s.durationMinutes))))
        .firstOrNull;
    final course =
        state.enrolledCourses.where((c) => state.progressOf(c) < 1).firstOrNull;
    String title = 'What would you like to learn?';
    String subtitle = 'Explore subjects and book time with a peer mentor.';
    String action = 'Find a mentor';
    VoidCallback open = onExplore;
    if (session != null) {
      title = session.title;
      subtitle = '${session.tutorName} · ${Fmt.time(session.dateTime)}';
      action = 'Join session';
      open = () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => session.type == SessionType.group
                  ? GroupSessionScreen(session: session)
                  : LiveVideoScreen(session: session)));
    } else if (course != null) {
      title = course.title;
      subtitle =
          '${(state.progressOf(course) * 100).round()}% complete · ${course.tutorName}';
      action = 'Continue learning';
      open = () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => CourseDetailsScreen(course: course)));
    }
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final intro =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (!wide) const SizedBox(width: 148, height: 44, child: _OrbitalBook()),
      const SizedBox(height: 16),
      Text(title,
          style: (wide
                  ? Theme.of(context).textTheme.headlineLarge
                  : Theme.of(context).textTheme.headlineMedium)
              ?.copyWith(color: Colors.white)),
      const SizedBox(height: 8),
      Text(subtitle,
          style: const TextStyle(color: AppColors.primaryLight, fontSize: 16)),
      const SizedBox(height: 24),
      FilledButton.tonalIcon(
          onPressed: open,
          icon: const Icon(Icons.arrow_forward),
          label: Text(action),
          style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryLight,
              foregroundColor: AppColors.deepNavy)),
    ]);
    return Container(
        padding:
            EdgeInsets.all(MediaQuery.sizeOf(context).width >= 768 ? 32 : 24),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
                colors: [AppColors.deepNavy, Color(0xff2e4085)],
                end: Alignment.bottomRight)),
        child: wide
            ? Row(children: [
                Expanded(flex: 3, child: intro),
                const SizedBox(width: 24),
                const Expanded(
                    flex: 2,
                    child:
                        AspectRatio(aspectRatio: 1.7, child: _OrbitalBook())),
              ])
            : intro);
  }
}

/// A brief entrance hands off to the dashboard's vertical scroll position.
class _OrbitalBook extends StatelessWidget {
  const _OrbitalBook();

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final scroll = still ? null : Scrollable.maybeOf(context)?.position;
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: still ? 1 : 0, end: 1),
        duration: still ? Duration.zero : const Duration(milliseconds: 1650),
        curve: Curves.easeOutCubic,
        builder: (context, progress, child) => CustomPaint(
          painter: _BookArt(still ? 1 : progress, scroll),
        ),
      ),
    );
  }
}

class _BookArt extends CustomPainter {
  _BookArt(this.entrance, this.scroll) : super(repaint: scroll);
  final double entrance;
  final ScrollPosition? scroll;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 200, size.height / 110);
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    final offset = scroll != null && scroll!.hasPixels ? scroll!.pixels : 0.0;
    final phase = entrance * math.pi * 1.35 + offset * 0.014;
    final halo = Paint()
      ..shader = const RadialGradient(colors: [
        Color(0x6044d9fc),
        Color(0x003984eb),
      ]).createShader(Rect.fromCircle(center: Offset.zero, radius: 80));
    canvas.drawOval(const Rect.fromLTWH(-90, -52, 180, 104), halo);

    canvas.save();
    canvas.translate(0, 7 * (1 - entrance) + 2 * math.sin(offset * 0.015));
    canvas.rotate(-0.09 + 0.05 * math.sin(phase));
    canvas.scale(0.73);
    canvas.translate(-80, -50);
    for (final (offset, color) in [
      (16.0, const Color(0xff667adb)),
      (8.0, const Color(0xffa6b8ff)),
      (0.0, const Color(0xffe8eeff))
    ]) {
      canvas.save();
      canvas.translate(0, offset * (1 + 0.7 * (1 - entrance)));
      final page = Path()
        ..moveTo(9, 17)
        ..quadraticBezierTo(52, 1, 80, 28)
        ..quadraticBezierTo(109, 1, 151, 17)
        ..lineTo(140, 64)
        ..quadraticBezierTo(108, 55, 80, 78)
        ..quadraticBezierTo(54, 55, 20, 64)
        ..close();
      canvas.drawPath(page, Paint()..color = color);
      canvas.restore();
    }
    final ink = Paint()
      ..color = const Color(0xff758bd3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final y in [27.0, 36.0, 45.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(28, y)
            ..quadraticBezierTo(48, y - 6, 66, y + 5),
          ink);
      canvas.drawPath(
          Path()
            ..moveTo(94, y + 5)
            ..quadraticBezierTo(114, y - 6, 132, y),
          ink);
    }
    canvas.restore();

    // Two tilted paths carry a fading signal around the floating pages.
    for (final (tilt, shift, tint) in [
      (-0.24, 0.0, const Color(0xff70f5ff)),
      (0.28, math.pi, const Color(0xffc2adff)),
    ]) {
      canvas.save();
      canvas.rotate(tilt);
      const orbit = Rect.fromLTWH(-88, -22, 176, 44);
      final rail = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = tint.withValues(alpha: 0.32);
      canvas.drawOval(orbit, rail);
      final angle = phase + shift;
      for (var i = 0; i < 8; i++) {
        rail.color = tint.withValues(alpha: (i + 1) / 10);
        canvas.drawArc(orbit, angle - (8 - i) * 0.09, 0.095, false, rail);
      }
      final point = Offset(88 * math.cos(angle), 22 * math.sin(angle));
      canvas.drawCircle(
          point, 5, Paint()..color = tint.withValues(alpha: 0.22));
      canvas.drawCircle(point, 2.1, Paint()..color = tint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BookArt oldDelegate) =>
      entrance != oldDelegate.entrance || scroll != oldDelegate.scroll;
}
