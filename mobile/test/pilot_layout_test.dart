import 'dart:io';
import 'package:peer_learning_mobile/models/models.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_learning_mobile/core/theme/app_theme.dart';
import 'package:peer_learning_mobile/mock_data/mock_data.dart';
import 'package:peer_learning_mobile/state/app_state.dart';
import 'package:peer_learning_mobile/features/authentication/login_screen.dart';
import 'package:peer_learning_mobile/features/dashboard/learner_dashboard.dart';
import 'package:peer_learning_mobile/features/tutors/explore_screen.dart';
import 'package:peer_learning_mobile/features/tutors/tutor_profile_screen.dart';
import 'package:peer_learning_mobile/features/tutors/booking_screen.dart';
import 'package:peer_learning_mobile/features/content/course_reader_screen.dart';
import 'package:peer_learning_mobile/features/dashboard/tutor_dashboard.dart';
import 'package:peer_learning_mobile/features/mentor/content_review_screen.dart';

class _LayoutState extends AppState {
  @override
  Future<List<Session>> availableSlots(String tutorId) async => [];
}

void main() {
  setUpAll(() async {
    const path = String.fromEnvironment('CAPTURE_FONT');
    if (path.isEmpty) return;
    final bytes = await File(path).readAsBytes();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });
  final tutor = MockData.tutors.first;
  final screens = <String, Widget>{
    'sign-in': const LoginScreen(),
    'learner-home': LearnerDashboard(onTab: (_) {}, onExplore: ({subject, tab = 0}) {}),
    'explore': const ExploreScreen(),
    'tutor-profile': TutorProfileScreen(tutor: tutor),
    'booking': BookingScreen(tutor: tutor),
    'lesson': CourseReaderScreen(course: MockData.courses.firstWhere((c) => c.lessons.isNotEmpty)),
    'tutor-home': TutorDashboard(onTab: (_) {}),
    'review': ContentReviewScreen(submission: MockData.submissions().first),
  };
  for (final width in [360, 412, 768, 1440]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} at ${width}px', (tester) async {
        await tester.binding.setSurfaceSize(Size(width.toDouble(), 850));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final state = _LayoutState()..name = 'Alex';
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(key: key, child: AppScope(notifier: state,
          child: MaterialApp(theme: AppTheme.lightTheme.copyWith(textTheme: AppTheme.lightTheme.textTheme.apply(fontFamily: 'Roboto')), home: Scaffold(body: entry.value)))));
        await tester.pump();
        const phase = String.fromEnvironment('CAPTURE');
        if (phase.isNotEmpty) {
          await tester.runAsync(() async {
            final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final image = await box.toImage();
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            final file = File('../docs/screens/$phase/${entry.key}-$width.png');
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
