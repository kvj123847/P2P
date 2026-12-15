import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../services/api_service.dart';
import '../tutors/tutor_profile_screen.dart';
import 'course_reader_screen.dart';
import 'video_course_screen.dart';

class CourseDetailsScreen extends StatefulWidget {
  final Course course;

  const CourseDetailsScreen({super.key, required this.course});

  static Widget playerFor(Course c, {int lesson = 0}) =>
      c.lessons.elementAtOrNull(lesson)?.videoUrl != null
          ? VideoCourseScreen(course: c, startLesson: lesson)
          : CourseReaderScreen(course: c, startLesson: lesson);

  @override
  State<CourseDetailsScreen> createState() => _CourseDetailsState();
}

class _CourseDetailsState extends State<CourseDetailsScreen> {
  late Future<Course> details =
      AppScope.read(context).courseDetails(widget.course);
  bool saving = false;
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  double get collapse =>
      scroll.hasClients ? (scroll.offset / 150).clamp(0, 1) : 0;

  void _open(BuildContext context, Course course, {int? lesson}) {
    if (course.lessons.isEmpty) {
      showSnack(context, 'No lessons are available yet.');
      return;
    }
    final done = AppScope.read(context).completedLessons[course.id] ?? {};
    final next =
        course.lessons.asMap().keys.where((i) => !done.contains(i)).firstOrNull;
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => CourseDetailsScreen.playerFor(course,
                lesson: lesson ?? next ?? 0)));
  }

  Future<void> _buy(BuildContext context, Course course) async {
    if (saving) return;
    setState(() => saving = true);
    final error = await AppScope.read(context).enroll(course);
    if (!context.mounted) return;
    setState(() => saving = false);
    if (error != null) {
      showSnack(context, error);
      return;
    }
    _open(context, course);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Course>(
      future: details,
      builder: (context, snapshot) {
        if (snapshot.hasData) return _detail(context, snapshot.requireData);
        final error = snapshot.error;
        return Scaffold(
            appBar: AppBar(title: Text(widget.course.title)),
            body: Center(
                child: error == null
                    ? const CircularProgressIndicator()
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(error is ApiException
                            ? error.message
                            : 'Course unavailable'),
                        TextButton(
                            onPressed: () => setState(() {
                                  details = AppScope.read(context)
                                      .courseDetails(widget.course);
                                }),
                            child: const Text('Try again')),
                      ])));
      });

  Widget _detail(BuildContext context, Course course) {
    final state = AppScope.of(context);
    final enrolled = state.isEnrolled(course);
    final tutor = state.tutorById(course.tutorId);
    final progress = state.progressOf(course);

    return Scaffold(
      appBar: AppBar(
        title: AnimatedBuilder(
            animation: scroll,
            builder: (_, __) => Opacity(
                opacity: collapse,
                child: Text(course.title,
                    maxLines: 1, overflow: TextOverflow.ellipsis))),
      ),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: ListView(
                controller: scroll,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                children: [
                  if (enrolled)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.video_call),
                      label: const Text('Request a 1:1 video call'),
                      onPressed: saving ? null : () async {
                        setState(() => saving = true);
                        try {
                          await ApiClient().postCore('/workspace/courses/${course.id}/call-request');
                          if (context.mounted) showSnack(context, 'Request sent. Check Sessions for your invitation.');
                        } on ApiException catch (e) {
                          if (context.mounted) showSnack(context, e.message);
                        } finally {
                          if (mounted) setState(() => saving = false);
                        }
                      },
                    ),
                  ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: SizedBox(
                          height: 168,
                          child: AnimatedBuilder(
                              animation: scroll,
                              child: CourseThumbnail(
                                  course: course, height: 168, radius: 0),
                              builder: (_, child) => Transform.translate(
                                  offset: Offset(
                                      0,
                                      MediaQuery.disableAnimationsOf(context)
                                          ? 0
                                          : collapse * 16),
                                  child: child)))),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 6,
                    children: [
                      StatusChip(
                          label: course.subject, color: AppColors.primary),
                      StatusChip(
                        label: course.type == CourseType.video
                            ? 'Video course'
                            : 'Text course',
                        color: const Color(0xFF7C3AED),
                      ),
                      const StatusChip(
                          label: 'Mentor approved',
                          color: AppColors.success,
                          icon: Icons.verified),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                      animation: scroll,
                      child: Text(course.title,
                          style: Theme.of(context).textTheme.headlineMedium),
                      builder: (_, child) =>
                          Opacity(opacity: 1 - collapse, child: child)),
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Icon(Icons.star_rounded, color: Colors.amber),
                      Text(
                          course.rating == 0
                              ? 'New'
                              : course.rating.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 16),
                      const Icon(Icons.people_outline,
                          size: 20, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text('${course.students} students',
                          style:
                              const TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(width: 16),
                      const Icon(Icons.list_alt,
                          size: 20, color: AppColors.textSecondary),
                      const SizedBox(width: 4),
                      Text('${course.lessons.length} lessons',
                          style:
                              const TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 18),
                  AppCard(
                    onTap: tutor == null
                        ? null
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      TutorProfileScreen(tutor: tutor)),
                            ),
                    child: Row(
                      children: [
                        InitialsAvatar(
                            name: course.tutorName,
                            color: tutor?.avatarColor ?? AppColors.primary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(course.tutorName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Text(tutor?.institution ?? 'Peer mentor',
                                  style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13)),
                            ],
                          ),
                        ),
                        if (tutor != null) const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                  if (enrolled) ...[
                    const SizedBox(height: 18),
                    Text('Your progress: ${(progress * 100).round()}%',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: AppColors.border),
                    ),
                  ],
                  const SizedBox(height: 22),
                  const SectionHeader(title: 'About this course'),
                  Text(course.description, style: const TextStyle(height: 1.5)),
                  const SizedBox(height: 22),
                  const SectionHeader(title: 'Course content'),
                  for (var i = 0; i < course.lessons.length; i++)
                    _LessonRow(
                      index: i,
                      lesson: course.lessons[i],
                      isVideo: course.type == CourseType.video,
                      locked: !enrolled && i > 0,
                      done: state.isLessonDone(course, i),
                      preview: !enrolled && i == 0,
                      onTap: () {
                        if (enrolled || i == 0) {
                          _open(context, course, lesson: i);
                        } else {
                          showSnack(context, 'Enroll to unlock this lesson');
                        }
                      },
                    ),
                ],
              ))),
      bottomNavigationBar: SafeArea(
          top: false,
          child: Align(
              heightFactor: 1,
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                    child: enrolled
                        ? PrimaryButton(
                            label: progress == 0
                                ? 'Start learning'
                                : 'Continue learning',
                            icon: Icons.play_arrow_rounded,
                            onPressed: () => _open(context, course),
                          )
                        : Row(
                            children: [
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('Price',
                                      style: TextStyle(
                                          color: AppColors.textSecondary)),
                                  Text(Fmt.money(course.price),
                                      style: TextStyle(
                                        fontSize: 22,
                                        fontWeight: FontWeight.w800,
                                        color: course.isFree
                                            ? AppColors.success
                                            : AppColors.textPrimary,
                                      )),
                                ],
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: PrimaryButton(
                                  label: course.isFree
                                      ? 'Enroll free'
                                      : 'Paid enrollment unavailable',
                                  loading: saving,
                                  onPressed: course.isFree
                                      ? () => _buy(context, course)
                                      : null,
                                ),
                              ),
                            ],
                          ),
                  )))),
    );
  }
}

class _LessonRow extends StatelessWidget {
  final int index;
  final Lesson lesson;
  final bool isVideo;
  final bool locked;
  final bool done;
  final bool preview;
  final VoidCallback onTap;

  const _LessonRow({
    required this.index,
    required this.lesson,
    required this.isVideo,
    required this.locked,
    required this.done,
    required this.preview,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor:
                  done ? AppColors.success : AppColors.primaryLight,
              child: done
                  ? const Icon(Icons.check, size: 18, color: Colors.white)
                  : Text('${index + 1}',
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(lesson.title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(lesson.duration,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            if (preview)
              const StatusChip(label: 'Preview', color: AppColors.success)
            else
              Icon(
                locked
                    ? Icons.lock_outline
                    : (isVideo
                        ? Icons.play_circle_outline
                        : Icons.article_outlined),
                color: locked ? AppColors.textSecondary : AppColors.primary,
              ),
          ],
        ),
      ),
    );
  }
}
