import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../chat/chat_screen.dart';
import '../content/course_details_screen.dart';
import 'booking_screen.dart';

class TutorProfileScreen extends StatefulWidget {
  final Tutor tutor;
  const TutorProfileScreen({super.key, required this.tutor});
  @override
  State<TutorProfileScreen> createState() => _TutorProfileScreenState();
}

class _TutorProfileScreenState extends State<TutorProfileScreen> {
  Tutor get tutor => widget.tutor;
  late Future<List<Session>> availability = fetch();
  Future<List<Session>> fetch() =>
      AppScope.read(context).availableSlots(tutor.id);

  Future<void> chat() async {
    try {
      final thread = await AppScope.read(context).openChatWith(tutor);
      if (mounted) {
        Navigator.push(context,
            MaterialPageRoute(builder: (_) => ChatScreen(thread: thread)));
      }
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Widget bookingPanel() => AppCard(
      child: FutureBuilder<List<Session>>(
          future: availability,
          builder: (context, snapshot) {
            final next = snapshot.data?.firstOrNull;
            return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.event_available_outlined,
                      color: AppColors.primary),
                  const SizedBox(height: 12),
                  Text('Availability',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  if (snapshot.connectionState != ConnectionState.done)
                    const LinearProgressIndicator()
                  else if (next != null) ...[
                    Text(
                        'Next session · ${Fmt.dateTime(next.dateTime)} ${next.dateTime.timeZoneName}'),
                    const SizedBox(height: 4),
                    Text(
                        '${next.durationMinutes} min · ${Fmt.money(next.price)}'),
                    const SizedBox(height: 16),
                    PrimaryButton(
                        label: 'Book a session',
                        onPressed: () async {
                          await Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => BookingScreen(tutor: tutor)));
                          if (mounted) {
                            setState(() {
                              availability = fetch();
                            });
                          }
                        }),
                  ] else ...[
                    Text(snapshot.hasError
                        ? 'Availability could not be loaded.'
                        : 'No free sessions are listed right now.'),
                    TextButton(
                        onPressed: () => setState(() {
                              availability = fetch();
                            }),
                        child: const Text('Refresh availability')),
                  ],
                ]);
          }));

  @override
  Widget build(BuildContext context) {
    final courses = AppScope.of(context).coursesByTutor(tutor.id);
    final wide = MediaQuery.sizeOf(context).width >= 840;
    final identity = AppCard(
        color: AppColors.primaryLight,
        padding: const EdgeInsets.all(24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InitialsAvatar(
              name: tutor.name,
              photoUrl: tutor.avatarUrl,
              color: tutor.avatarColor,
              radius: 36,
              online: tutor.online),
          const SizedBox(height: 16),
          Text(tutor.name, style: Theme.of(context).textTheme.headlineMedium),
          if (tutor.institution.isNotEmpty) Text(tutor.institution),
          const SizedBox(height: 12),
          Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [for (final s in tutor.subjects) Chip(label: Text(s))]),
        ]));
    final details =
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader(title: 'About the mentor'),
      Text(tutor.bio.isEmpty ? 'This tutor has yet to add a bio.' : tutor.bio),
      TextButton.icon(
          onPressed: chat,
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('Message mentor')),
      const SizedBox(height: 16),
      const SectionHeader(title: 'Reviews'),
      Text(tutor.reviews == 0
          ? 'No reviews yet'
          : '${tutor.rating} from ${tutor.reviews} reviews'),
      if (courses.isNotEmpty) ...[
        const SizedBox(height: 24),
        const SectionHeader(title: 'Courses'),
        for (final c in courses)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: CourseListTile(
                  course: c,
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => CourseDetailsScreen(course: c))))),
      ],
    ]);
    return Scaffold(
        appBar: AppBar(title: const Text('Mentor profile')),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                    children: [
                      if (wide)
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 3, child: identity),
                              const SizedBox(width: 24),
                              Expanded(flex: 2, child: bookingPanel()),
                            ])
                      else ...[
                        identity,
                        const SizedBox(height: 16),
                        bookingPanel()
                      ],
                      const SizedBox(height: 24),
                      details,
                    ]))));
  }
}
