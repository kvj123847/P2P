import 'dart:io';
import 'dart:async';
import 'package:peer_learning_mobile/core/widgets/cards.dart';
import 'package:peer_learning_mobile/features/dashboard/main_shell.dart';
import 'package:peer_learning_mobile/models/models.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_learning_mobile/core/theme/app_theme.dart';
import 'fixtures/mock_data.dart';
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
  List<Tutor> get visibleTutors => [MockData.tutors.first];
  @override
  List<Course> get visibleCourses => MockData.courses.take(2).toList();
  final booking = Completer<void>();
  final slot = Session(
      id: 'slot',
      title: 'Problem solving practice',
      tutorName: MockData.tutors.first.name,
      subject: 'Maths',
      type: SessionType.oneToOne,
      dateTime: DateTime(2027, 1, 4, 10),
      durationMinutes: 45,
      participants: 1,
      status: SessionStatus.upcoming,
      price: 0);
  @override
  Future<List<Session>> availableSlots(String tutorId) async => [slot];
  @override
  Future<void> bookSession(Session slot) async {
    await booking.future;
    sessions = [slot];
    notifyListeners();
  }
}

void main() {
  setUpAll(() async {
    const path = String.fromEnvironment('CAPTURE_FONT');
    if (path.isEmpty) return;
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    final bytes = await File(path).readAsBytes();
    await (FontLoader('Roboto')
          ..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
  });
  testWidgets('Learner can find a tutor and review a slot before booking',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 850);
    addTearDown(tester.view.reset);
    final state = _LayoutState();
    await tester.pumpWidget(AppScope(
        notifier: state,
        child: MaterialApp(
            theme: AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    textScaler: const TextScaler.linear(1.3),
                    disableAnimations: true),
                child: child!),
            home: const MainShell())));
    Future<void> tap(String label) async {
      final target = find.text(label).first;
      await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Find a mentor');
    await tester.enterText(
        find.byType(TextField), state.visibleTutors.first.name);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TutorCard).first);
    await tester.pumpAndSettle();
    await tap('Book a session');
    await tap(state.slot.title);
    await tap('Review booking');
    expect(find.textContaining('45 min'), findsOneWidget);
    await tester.tap(find.text('Confirm booking'));
    await tester.pump();
    expect(find.text('Booking confirmed'), findsNothing);
    state.booking.complete();
    await tester.pumpAndSettle();
    expect(find.text('Booking confirmed'), findsOneWidget);
    await tap('View sessions');
    expect(find.text(state.slot.title), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        state.visibleTutors.first.name);
  });
  final tutor = MockData.tutors.first;
  final screens = <String, Widget>{
    'sign-in': const LoginScreen(),
    'learner-home':
        LearnerDashboard(onTab: (_) {}, onExplore: ({subject, tab = 0}) {}),
    'explore': const ExploreScreen(),
    'tutor-profile': TutorProfileScreen(tutor: tutor),
    'booking': BookingScreen(tutor: tutor),
    'lesson': CourseReaderScreen(
        course: MockData.courses.firstWhere((c) => c.lessons.isNotEmpty)),
    'tutor-home': TutorDashboard(onTab: (_) {}),
    'review': ContentReviewScreen(submission: MockData.submissions().first),
  };
  for (final width in [360, 412, 768, 1440]) {
    for (final entry in screens.entries) {
      testWidgets('${entry.key} at ${width}px', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 850);
        addTearDown(tester.view.reset);
        final state = _LayoutState()..name = 'Alex';
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
            key: key,
            child: AppScope(
                notifier: state,
                child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.lightTheme.copyWith(
                        textTheme: AppTheme.lightTheme.textTheme
                            .apply(fontFamily: 'Roboto')),
                    home: Scaffold(body: entry.value)))));
        await tester.pump();
        const phase = String.fromEnvironment('CAPTURE');
        if (phase.isNotEmpty) {
          await tester.runAsync(() async {
            final box = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final image = await box.toImage();
            final bytes =
                await image.toByteData(format: ui.ImageByteFormat.png);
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
