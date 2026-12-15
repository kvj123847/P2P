import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peer_learning_mobile/features/authentication/splash_screen.dart';
import 'package:peer_learning_mobile/services/api_service.dart';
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

class _UnavailableSession extends _AuthFixture {
  @override
  Future<bool> restoreSession() async => throw Exception('Service unavailable');
}

void main() {
  testWidgets(
      'a failed restore offers a fresh sign-in and preserves pending onboarding',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues(
        {'access_token': 'old', 'pending_welcome_tour_test': '1'});
    await tester.pumpWidget(AppScope(
        notifier: _UnavailableSession(),
        child: const MaterialApp(home: SplashScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Sign in again'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(await ApiClient().hasAccessToken(), isFalse);
    expect(await ApiClient().hasPendingTour('test'), isTrue);
  });

  Widget app(Widget screen) =>
      AppScope(notifier: _AuthFixture(), child: MaterialApp(home: screen));

  testWidgets('reload resumes a new account tour until the user dismisses it',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    final user = {
      'id': 'new-user',
      'roles': ['LEARNER']
    };
    final transport = MockClient((request) async {
      final data = request.url.path.endsWith('/auth/signup')
          ? {'user': user, 'accessToken': 'access', 'refreshToken': 'refresh'}
          : request.url.path.endsWith('/users/me/profile')
              ? user
              : [];
      return http.Response(jsonEncode({'data': data}), 200);
    });
    AppState session() => AppState(api: ApiClient(client: transport));
    final signup = session();
    expect(
        await signup.signUp(
            fullName: 'Tour Learner',
            emailAddress: 'tour@example.com',
            ageTier: AgeTier.college,
            selectedRole: UserRole.learner,
            password: 'Example123!'),
        isNull);
    await tester.pumpWidget(AppScope(
        notifier: session(), child: const MaterialApp(home: SplashScreen())));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeTour), findsOneWidget);
    await tester.tap(find.text('Skip tour'));
    await tester.pumpAndSettle();
    final after = session();
    expect(await after.restoreSession(), isTrue);
    expect(after.welcomeTourPending, isFalse);
  });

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
    await tester.ensureVisible(find.text('Create student account'));
    await tester.tap(find.text('Create student account'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeTour), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(0, -650));
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Home'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    final surface = tester
        .widget<ClipRRect>(find.byKey(const ValueKey('dashboard-entrance')));
    expect(surface.clipBehavior, Clip.antiAlias);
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
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    final surface = tester
        .widget<ClipRRect>(find.byKey(const ValueKey('dashboard-entrance')));
    expect(surface.clipBehavior, Clip.antiAlias);
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byType(WelcomeTour), findsNothing);
  });
  testWidgets('a tutor can skip directly to Home', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(app(const WelcomeTour(role: UserRole.tutor)));
    expect(find.text('Build your first course.'), findsOneWidget);
    await tester.tap(find.text('Skip tour'));
    await tester.pumpAndSettle();
    expect(find.byType(MainShell), findsOneWidget);
    expect(find.byKey(const ValueKey('dashboard-entrance')), findsNothing);
  });
}
