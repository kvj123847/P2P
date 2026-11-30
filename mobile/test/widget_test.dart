import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:peer_learning_mobile/app.dart';
import 'package:peer_learning_mobile/features/content/course_reader_screen.dart';
import 'package:peer_learning_mobile/features/onboarding/age_verification_screen.dart';
import 'package:peer_learning_mobile/features/payments/payment_history_screen.dart';
import 'package:peer_learning_mobile/models/models.dart';
import 'package:peer_learning_mobile/mock_data/mock_data.dart';
import 'package:peer_learning_mobile/state/app_state.dart';

void main() {
  testWidgets('Splash screen leads to the login screen', (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      AppScope(notifier: AppState(), child: const PeerTeachingApp()),
    );

    expect(find.text('Learn Share Grow'), findsOneWidget);

    // Let the splash timer finish and the fade transition complete.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets('Age verification does not simulate upload or allow continuation',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: AgeVerificationScreen()),
    );

    expect(find.textContaining('Age verification is not available'),
        findsOneWidget);
    expect(find.text('Upload school / college ID card'), findsNothing);
    final continueButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'CONTINUE'));
    expect(continueButton.onPressed, isNull);
  });

  testWidgets('Payment history does not show a fake balance or top-up controls',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: PaymentHistoryScreen()),
    );

    expect(find.text('Payments unavailable in this pilot'), findsOneWidget);
    expect(find.textContaining('Wallet credits'), findsNothing);
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('Empty course lessons cannot be marked complete', (tester) async {
    final source =
        MockData.courses.firstWhere((course) => course.lessons.isNotEmpty);
    final course = Course(
      id: source.id,
      title: source.title,
      tutorId: source.tutorId,
      tutorName: source.tutorName,
      subject: source.subject,
      type: source.type,
      price: source.price,
      rating: source.rating,
      students: source.students,
      description: source.description,
      lessons: [
        Lesson(title: 'Empty lesson', duration: '5 min'),
      ],
      tier: source.tier,
      color: source.color,
      icon: source.icon,
    );
    await tester.pumpWidget(
      AppScope(
        notifier: AppState(),
        child: MaterialApp(home: CourseReaderScreen(course: course)),
      ),
    );
    await tester.pump();

    expect(find.text('Lesson content unavailable'), findsOneWidget);
    expect(find.text('Mark as complete'), findsNothing);
  });
}
