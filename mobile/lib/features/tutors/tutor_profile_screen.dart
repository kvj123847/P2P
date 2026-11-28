import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../chat/chat_screen.dart';
import '../content/course_details_screen.dart';
import 'booking_screen.dart';

class TutorProfileScreen extends StatelessWidget {
  final Tutor tutor;

  const TutorProfileScreen({super.key, required this.tutor});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final courses = state.coursesByTutor(tutor.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tutor Profile'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
        children: [
          Center(
            child: InitialsAvatar(
                name: tutor.name, color: tutor.avatarColor, radius: 48, online: tutor.online),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(tutor.name,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(tutor.institution,
                style: const TextStyle(color: AppColors.textSecondary)),
          ),
          const SizedBox(height: 8),
          Center(child: Text(tutor.reviews == 0 ? 'No reviews yet' : '${tutor.rating} from ${tutor.reviews} reviews')),
          const SizedBox(height: 24),
          const SectionHeader(title: 'About'),
          Text(tutor.bio, style: const TextStyle(height: 1.5)),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Subjects'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tutor.subjects
                .map((s) => Chip(label: Text(s)))
                .toList(),
          ),
          const SizedBox(height: 20),
          if (courses.isNotEmpty) ...[
            const SizedBox(height: 20),
            const SectionHeader(title: 'Courses'),
            for (final c in courses) ...[
              CourseListTile(
                course: c,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CourseDetailsScreen(course: c)),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 20),
        ],
      ),
      bottomSheet: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 52,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(56, 52),
                ),
                onPressed: () async {
                  try {
                  final thread = await AppScope.read(context).openChatWith(tutor);
                  if (!context.mounted) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ChatScreen(thread: thread)),
                  );
                  } on ApiException catch (e) { if (context.mounted) showSnack(context, e.message); }
                },
                child: const Icon(Icons.chat_bubble_outline),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: PrimaryButton(
                label: 'Book a session',
                icon: Icons.event_available,
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => BookingScreen(tutor: tutor)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
