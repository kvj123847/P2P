import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peer_learning_mobile/features/authentication/login_screen.dart';
import 'package:peer_learning_mobile/features/authentication/signup_screen.dart';
import 'package:peer_learning_mobile/features/dashboard/main_shell.dart';
import 'package:peer_learning_mobile/features/onboarding/welcome_tour.dart';
import 'package:peer_learning_mobile/models/models.dart';
import 'package:peer_learning_mobile/state/app_state.dart';

class _AuthFixture extends AppState {
  @override
  Future<String?> login(String emailOrPhone, String password) async => null;

  @override
  Future<String?> signUp(
          {required String fullName,
          required String emailAddress,
          required AgeTier ageTier,
          required UserRole selectedRole,
          required String password}) async =>
      null;
}

void main() {
  Widget app(Widget screen) =>
      AppScope(notifier: _AuthFixture(), child: MaterialApp(home: screen));

  testWidgets('new account can scroll through the tour and finish at Home',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const SignupScreen()));
    final fields = find.byType(TextFormField);
    for (final pair in [
      'Test Learner',
      'learner@example.com',
      'Example123!',
      'Example123!'
    ].asMap().entries) {
      await tester.enterText(fields.at(pair.key), pair.value);
    }
    await tester.tap(find.text('Age group'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('18 or older').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.ensureVisible(find.text('SIGN UP'));
    await tester.tap(find.text('SIGN UP'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeTour), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Home'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(WelcomeTour), findsNothing);
  });

  testWidgets('returning login enters Home directly', (tester) async {
    await tester.pumpWidget(app(const LoginScreen()));
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'learner@example.com');
    await tester.enterText(fields.last, 'Example123!');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(WelcomeTour), findsNothing);
  });
  testWidgets('a tutor can skip directly to Home', (tester) async {
    await tester.pumpWidget(app(const WelcomeTour(role: UserRole.tutor)));
    expect(find.text('Build your first course.'), findsOneWidget);
    await tester.tap(find.text('Skip tour'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
  });
}
