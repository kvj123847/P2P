import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../constants/app_colors.dart';
import '../utils/formatters.dart';
import 'common_widgets.dart';

/// Lightweight course covers rendered from the subject without a network request.
class CourseThumbnail extends StatelessWidget {
  final Course course;
  final double height;
  final double radius;

  const CourseThumbnail({
    super.key,
    required this.course,
    this.height = 110,
    this.radius = 14,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          colors: [
            AppColors.deepNavy,
            Color.lerp(AppColors.deepNavy, course.color, .62)!
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: CustomPaint(painter: _CoverArt(course.subject)))),
          Positioned(
            left: 10,
            top: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(60),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    course.type == CourseType.video
                        ? Icons.play_circle_fill
                        : Icons.article,
                    color: Colors.white,
                    size: 13,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    course.type == CourseType.video ? 'Video' : 'Text',
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverArt extends CustomPainter {
  const _CoverArt(this.subject);
  final String subject;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width * .58, size.height * .55);
    final scale = size.shortestSide / 110;
    canvas.scale(scale, scale);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final name = subject.toLowerCase();
    for (var layer = 0; layer < 3; layer++) {
      stroke.color = [
        const Color(0xff8099cf),
        const Color(0xffb0c5f0),
        Colors.white
      ][layer];
      canvas.translate(3, -3);
      if (RegExp('programm|computer|coding|python').hasMatch(name)) {
        canvas.drawPath(
            Path()
              ..moveTo(-12, -18)
              ..lineTo(-31, 0)
              ..lineTo(-12, 18)
              ..moveTo(12, -18)
              ..lineTo(31, 0)
              ..lineTo(12, 18)
              ..moveTo(5, -20)
              ..lineTo(-5, 20),
            stroke);
      } else if (RegExp('language|communicat|english').hasMatch(name)) {
        canvas.drawPath(
            Path()
              ..moveTo(-28, -13)
              ..quadraticBezierTo(-28, -20, -20, -20)
              ..lineTo(21, -20)
              ..quadraticBezierTo(30, -20, 30, -10)
              ..lineTo(30, 8)
              ..quadraticBezierTo(30, 16, 20, 16)
              ..lineTo(-7, 16)
              ..lineTo(-20, 26)
              ..lineTo(-20, 16)
              ..quadraticBezierTo(-28, 16, -28, 6)
              ..close(),
            stroke);
      } else {
        canvas.save();
        canvas.rotate(layer * 1.04);
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 68, height: 28),
            stroke);
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_CoverArt oldDelegate) => oldDelegate.subject != subject;
}

/// Vertical course card for horizontal carousels.
class CourseCard extends StatelessWidget {
  final Course course;
  final VoidCallback onTap;
  final double? progress;
  final double width;

  const CourseCard({
    super.key,
    required this.course,
    required this.onTap,
    this.progress,
    this.width = 220,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AppCard(
        padding: const EdgeInsets.all(10),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CourseThumbnail(course: course),
            const SizedBox(height: 10),
            Text(
              course.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text('By ${course.tutorName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 8),
            if (progress != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColors.border,
                ),
              ),
              const SizedBox(height: 4),
              Text('${(progress! * 100).round()}% complete',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary)),
            ] else
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                  Text(
                      course.rating == 0
                          ? 'New'
                          : course.rating.toStringAsFixed(1),
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('${course.lessons.length} lessons',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
                  Text(
                    Fmt.money(course.price),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color:
                          course.isFree ? AppColors.success : AppColors.primary,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal list-row course card.
class CourseListTile extends StatelessWidget {
  final Course course;
  final VoidCallback onTap;

  const CourseListTile({super.key, required this.course, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(10),
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
              width: 90, child: CourseThumbnail(course: course, height: 80)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${course.tutorName} • ${course.subject}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.star_rounded,
                        color: Colors.amber, size: 16),
                    Text(
                        course.rating == 0
                            ? 'New'
                            : course.rating.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 13)),
                    const Spacer(),
                    Text(
                      Fmt.money(course.price),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: course.isFree
                            ? AppColors.success
                            : AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tutor row card.
class TutorCard extends StatelessWidget {
  final Tutor tutor;
  final VoidCallback onTap;

  const TutorCard({super.key, required this.tutor, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          InitialsAvatar(
              name: tutor.name,
              photoUrl: tutor.avatarUrl,
              color: tutor.avatarColor,
              radius: 28,
              online: tutor.online),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tutor.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 2),
                Text(tutor.institution,
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                          tutor.pricePerHour == 0
                              ? 'Free'
                              : '${Fmt.money(tutor.pricePerHour)}/hr',
                          style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700)),
                      if (tutor.reviews > 0)
                        Text('${tutor.rating.toStringAsFixed(1)} / 5'),
                    ]),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: tutor.subjects
                      .map(
                          (s) => StatusChip(label: s, color: AppColors.primary))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Session row card.
class SessionCard extends StatelessWidget {
  final Session session;
  final VoidCallback? onJoin;
  final VoidCallback? onTap;

  const SessionCard(
      {super.key, required this.session, this.onJoin, this.onTap});

  @override
  Widget build(BuildContext context) {
    final isGroup = session.type == SessionType.group;
    final upcoming = session.status == SessionStatus.upcoming;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isGroup ? AppColors.tutor : AppColors.learner,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isGroup ? Icons.groups_rounded : Icons.person_rounded,
                  color: isGroup ? AppColors.success : AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(session.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('with ${session.tutorName}',
                        style: const TextStyle(
                            color: AppColors.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
              StatusChip(
                label: isGroup ? 'Group' : '1:1',
                color: isGroup ? AppColors.success : AppColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.schedule,
                  size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${Fmt.dateTime(session.dateTime)} • ${session.durationMinutes} min',
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
              if (upcoming && onJoin != null)
                SizedBox(
                  height: 36,
                  child: ElevatedButton(
                    onPressed: onJoin,
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(80, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: const Text('Join', style: TextStyle(fontSize: 14)),
                  ),
                )
              else if (!upcoming)
                StatusChip(
                  label: session.status == SessionStatus.completed
                      ? 'Completed'
                      : 'Cancelled',
                  color: session.status == SessionStatus.completed
                      ? AppColors.textSecondary
                      : AppColors.error,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
