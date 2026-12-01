import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/api_service.dart';

/// Single source of truth for the prototype.
///
/// Uses Flutter's built-in [ChangeNotifier] + [InheritedNotifier] so the app
/// needs no extra packages. Any widget that calls `AppScope.of(context)`
/// rebuilds automatically when `notifyListeners()` is called.
///
/// When you add a backend, these methods are where API calls go
/// (e.g. `login()` -> POST /auth/login).
class AppState extends ChangeNotifier {
  AppState({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;
  int _homeGeneration = 0;
  bool loading = false;
  String? errorMessage;
  // ---------- User ----------
  bool isLoggedIn = false;
  bool welcomeTourPending = false;

  Future<void> finishWelcomeTour() async {
    if (!welcomeTourPending) return;
    await _api.finishTour(accountId);
    welcomeTourPending = false;
  }
  String accountId = '';
  String name = '';
  String email = '';
  String phone = '';
  String institution = '';
  String bio = '';
  List<String> interests = [];
  UserRole role = UserRole.learner;
  AgeTier tier = AgeTier.college;

  /// For the "Both" role: false = Learning mode, true = Teaching mode.
  bool teachingMode = false;

  // ---------- Learning ----------
  final Set<String> enrolledCourseIds = {};
  final Map<String, Set<int>> completedLessons = {};
  final List<Tutor> _tutors = [];
  final List<Course> _courses = [];

  // ---------- Sessions / chat / payments ----------
  List<Session> sessions = [];
  List<ChatThread> chats = [];
  List<PaymentTransaction> transactions = [];
  List<PaymentTransaction> earnings = [];
  double walletBalance = 0;
  double tutorBalance = 0;

  // ---------- Mentor review ----------
  final List<Submission> submissions = [];

  // ---------- Notifications ----------
  final List<AppNotification> notifications = [];

  // ======================================================
  // Auth
  // ======================================================

  Future<bool> restoreSession() async {
    if (!await _api.hasAccessToken()) return false;
    try {
      final data = await _api.getCore(Endpoints.profile);
      _applyUser(data['data'] as Map<String, dynamic>);
      welcomeTourPending = await _api.hasPendingTour(accountId);
      isLoggedIn = true;
      await loadHome();
      return true;
    } on ApiException catch (error) {
      if (error.statusCode == 401) {
        await _api.clearAccessToken();
        return false;
      }
      rethrow;
    }
  }

  Future<String?> login(String emailOrPhone, String password) async {
    try {
      final response = await _api.postCore(Endpoints.login, body: {
        'email': emailOrPhone,
        'password': password,
      });
      await _applyAuthResponse(response);
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<String?> signUp({
    required String fullName,
    required String emailAddress,
    required AgeTier ageTier,
    required UserRole selectedRole,
    required String password,
  }) async {
    try {
      final parts = fullName.trim().split(RegExp(r'\s+'));
      final response = await _api.postCore(Endpoints.signup, body: {
        'email': emailAddress,
        'password': password,
        'firstName': parts.first,
        'lastName': parts.length > 1 ? parts.sublist(1).join(' ') : '',
        'ageTier': ageTier.name.toUpperCase(),
        'role': selectedRole.name.toUpperCase(),
      });
      await _applyAuthResponse(response, newAccount: true);
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<void> _applyAuthResponse(Map<String, dynamic> response, {bool newAccount = false}) async {
    final data = (response['data'] as Map<String, dynamic>?) ?? response;
    final user = (data['user'] as Map<String, dynamic>?) ?? const {};
    final access = data['accessToken']?.toString();
    final refresh = data['refreshToken']?.toString();
    if (access == null || refresh == null) {
      throw const ApiException(500, 'Authentication response was incomplete');
    }
    final id = user['id'] as String;
    if (newAccount) await _api.startTour(id);
    welcomeTourPending = newAccount || await _api.hasPendingTour(id);
    await _api.saveAccessToken(access);
    await _api.saveRefreshToken(refresh);
    _applyUser(user);
    isLoggedIn = true;
    await loadHome();
    notifyListeners();
  }

  void _applyUser(Map<String, dynamic> user) {
    accountId = user['id'] as String;
    name = [user['firstName'], user['lastName']]
        .whereType<String>()
        .where((part) => part.isNotEmpty)
        .join(' ');
    bio = user['bio']?.toString() ?? bio;
    email = user['email']?.toString() ?? email;
    phone = user['phone']?.toString() ?? phone;
    tier = user['ageTier']?.toString().toLowerCase() == 'school'
        ? AgeTier.school
        : AgeTier.college;
    final roles = (user['roles'] as List<dynamic>?) ?? const [];
    final roleNames =
        roles.map((item) => item is Map ? item['role'] : item).toSet();
    role = roleNames.contains('ADMIN') ? UserRole.admin : roleNames.contains('MENTOR')
        ? UserRole.mentor
        : roleNames.contains('TUTOR') && roleNames.contains('LEARNER')
            ? UserRole.both
            : roleNames.contains('TUTOR')
                ? UserRole.tutor
                : UserRole.learner;
  }

  Future<void> loadHome() async {
    final generation = ++_homeGeneration;
    loading = true;
    errorMessage = null;
    notifyListeners();
    if (role == UserRole.mentor || role == UserRole.admin) submissions.clear();
    Future<void> load(
        String path, void Function(Map<String, dynamic>) apply) async {
      try {
        final data = await _api.getCore(path);
        if (generation == _homeGeneration) apply(data);
      } on ApiException catch (error) {
        if (generation == _homeGeneration) errorMessage = error.message;
      }
    }

    await Future.wait([
      load(Endpoints.profile,
          (data) => _applyUser(data['data'] as Map<String, dynamic>)),
      load(
          Endpoints.tutors,
          (data) => _tutors
            ..clear()
            ..addAll(_mapTutors(data))),
      load(Endpoints.courses, (data) {
        _courses
          ..clear()
          ..addAll(_mapCourses(data));
        enrolledCourseIds
          ..clear()
          ..addAll(_dataList(data)
              .where((row) => (row['enrollments'] as List?)?.isNotEmpty == true)
              .map((row) => row['id'] as String));
      }),
      load('/sessions/mine', (data) => sessions = _mapSessions(data)),
      load(Endpoints.chats, _applyInbox),
      load(Endpoints.notifications, _mapNotifications),
      if (role == UserRole.mentor || role == UserRole.admin) ...[
        load('/mentor/queue', (data) {
          submissions.addAll(_mapSubmissions(data));
        }),
        load('/mentor/history', (data) {
          submissions.addAll(_mapSubmissions(data));
        }),
      ] else if (role.canTeach)
        load('/mentor/my-submissions', (data) {
          submissions
            ..clear()
            ..addAll(_mapSubmissions(data));
        }),
    ]);
    if (generation == _homeGeneration) {
      loading = false;
      notifyListeners();
    }
  }

  Future<String> requestReset(String email) async {
    final response =
        await _api.postCore('/auth/forgot-password', body: {'email': email});
    return response['message'] as String;
  }

  Future<String?> setRole(UserRole r) async {
    if (!isLoggedIn) {
      role = r;
      teachingMode = r == UserRole.tutor;
      notifyListeners();
      return null;
    }
    if (r == UserRole.mentor) return 'Mentor access cannot be self-assigned';

    final desired = <String>{
      if (r.canLearn) 'LEARNER',
      if (r.canTeach) 'TUTOR',
    };
    try {
      final response = await _api.getCore('/roles/me');
      final data = response['data'] as Map<String, dynamic>;
      final records = data['roles'] as List? ?? const [];
      final current = records
          .whereType<Map>()
          .map((record) => record['role']?.toString())
          .whereType<String>()
          .toSet();
      for (final roleName in desired.difference(current)) {
        await _api.postCore('/roles/me', body: {'role': roleName});
      }
      for (final roleName in current.difference(desired)) {
        await _api.deleteCore('/roles/me/$roleName');
      }
      teachingMode = r == UserRole.tutor;
      await loadHome();
      return null;
    } on ApiException catch (error) {
      await loadHome();
      return error.message;
    }
  }

  void setTier(AgeTier t) {
    tier = t;
    loadHome();
    notifyListeners();
  }

  void completeProfile({
    required String institutionName,
    required String about,
    required List<String> selectedSubjects,
  }) {
    institution = institutionName;
    bio = about;
    interests = selectedSubjects;
    notifyListeners();
  }

  Future<String?> updateProfile(
      {required String newName, required String newBio}) async {
    final parts = newName.trim().split(RegExp(r'\s+'));
    if (parts.length < 2 || parts.first.isEmpty) {
      return 'Enter your first and last name';
    }
    try {
      final response = await _api.putCore(Endpoints.profile, body: {
        'firstName': parts.first,
        'lastName': parts.sublist(1).join(' '),
        'bio': newBio.trim(),
      });
      _applyUser(response['data'] as Map<String, dynamic>);
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  void toggleTeachingMode(bool value) {
    teachingMode = value;
    notifyListeners();
  }

  Future<void> logout() async {
    ++_homeGeneration;
    await _api.clearAccessToken();
    accountId = name = email = phone = institution = bio = '';
    tier = AgeTier.college;
    interests = [];
    loading = false;
    errorMessage = null;
    _tutors.clear();
    _courses.clear();
    sessions.clear();
    chats.clear();
    transactions.clear();
    earnings.clear();
    submissions.clear();
    notifications.clear();
    walletBalance = tutorBalance = 0;
    welcomeTourPending = false;
    isLoggedIn = false;
    role = UserRole.learner;
    teachingMode = false;
    enrolledCourseIds.clear();
    completedLessons.clear();
    notifyListeners();
  }

  // ======================================================
  // Tutors & courses (always filtered by age tier)
  // ======================================================

  List<Tutor> get visibleTutors => List.unmodifiable(_tutors);

  List<Course> get visibleCourses => List.unmodifiable(_courses);

  Tutor? tutorById(String id) {
    for (final t in _tutors) {
      if (t.id == id) return t;
    }
    return null;
  }

  List<Course> coursesByTutor(String tutorId) =>
      visibleCourses.where((c) => c.tutorId == tutorId).toList();

  bool isEnrolled(Course c) => enrolledCourseIds.contains(c.id);

  List<Course> get enrolledCourses =>
      visibleCourses.where((c) => enrolledCourseIds.contains(c.id)).toList();

  double progressOf(Course c) {
    if (c.lessons.isEmpty) return 0;
    final done = completedLessons[c.id]?.length ?? 0;
    return done / c.lessons.length;
  }

  bool isLessonDone(Course c, int index) =>
      completedLessons[c.id]?.contains(index) ?? false;

  Future<Course> courseDetails(Course summary) async {
    final response = await _api.getCore('/courses/${summary.id}');
    final data = response['data'] as Map<String, dynamic>;
    final rows = (data['lessons'] as List? ?? []).whereType<Map>().toList();
    final lessons = rows
        .map((row) => Lesson(
            id: row['id'],
            title: row['title'],
            body: row['content'] ?? '',
            videoUrl: row['videoUrl'],
            duration: ''))
        .toList();
    completedLessons[summary.id] = {
      for (var i = 0; i < rows.length; i++)
        if ((rows[i]['progress'] as List? ?? [])
            .any((p) => p['completedAt'] != null))
          i
    };
    return Course(
        id: summary.id,
        title: data['title'],
        tutorId: summary.tutorId,
        tutorName: summary.tutorName,
        subject: data['subject'],
        description: data['description'],
        type: lessons.any((l) => l.videoUrl != null)
            ? CourseType.video
            : CourseType.text,
        lessons: lessons,
        price: _asDouble(data['price']),
        rating: summary.rating,
        students: summary.students,
        tier: summary.tier,
        color: summary.color,
        icon: summary.icon);
  }

  Future<void> markLessonDone(Course c, int index) async {
    await _api.patchCore(
        '/courses/${c.id}/lessons/${c.lessons[index].id}/progress',
        body: {'completed': true});
    completedLessons.putIfAbsent(c.id, () => <int>{}).add(index);
    notifyListeners();
  }

  Future<String?> enroll(Course c, {String method = 'MOCK'}) async {
    try {
      if (!c.isFree) return 'Paid enrollment is unavailable during the pilot';
      await _api.postCore('/courses/${c.id}/enroll');
      enrolledCourseIds.add(c.id);
      _notify(
        'Enrolled successfully',
        'You can now access "${c.title}".',
        Icons.check_circle_outline,
      );
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  // ======================================================
  // Sessions
  // ======================================================

  List<Session> get upcomingSessions =>
      sessions.where((s) => s.status == SessionStatus.upcoming).toList()
        ..sort((a, b) => a.dateTime.compareTo(b.dateTime));

  List<Session> get pastSessions =>
      sessions.where((s) => s.status != SessionStatus.upcoming).toList()
        ..sort((a, b) => b.dateTime.compareTo(a.dateTime));

  Future<List<Session>> availableSlots(String tutorId) async {
    final response =
        await _api.getCore(Endpoints.sessions, query: {'tutorId': tutorId});
    return _mapSessions(response).where((s) => s.price == 0).toList();
  }

  Future<void> bookSession(Session slot) async {
    final response = await _api.postCore('/sessions/${slot.id}/book', body: {});
    final data = response['data'];
    final booking = data is Map ? data['booking'] : null;
    if (booking is! Map || booking['status'] != 'CONFIRMED') {
      throw const ApiException(422, 'Confirmation is unavailable. Check Sessions before trying again.');
    }
    await loadHome();
  }

  Future<void> createTeachingSession({
    required String title,
    required SessionType type,
    required DateTime when,
    required int minutes,
    required double price,
  }) async {
    if (price != 0) {
      throw const ApiException(
          400, 'Only free sessions are available during the pilot');
    }
    await _api.postCore(Endpoints.sessions, body: {
      'title': title,
      'description': 'Peer tutoring on $title.',
      'sessionType': type == SessionType.group ? 'GROUP' : 'ONE_ON_ONE',
      'subject': interests.firstOrNull ?? title,
      'price': 0,
      'currency': 'INR',
      'scheduledAt': when.toUtc().toIso8601String(),
      'durationMinutes': minutes,
    });
    await loadHome();
  }

  // ======================================================
  // Chat
  // ======================================================

  void _applyInbox(Map<String, dynamic> response) {
    chats = _dataList(response)
        .map((row) => ChatThread(
            id: row['id'],
            peerId: row['peerId'] ?? '',
            name: row['name'] ?? 'Peer',
            subtitle: row['preview'] ?? '',
            color: Colors.blue,
            messages: [],
            unread: row['unread'] ?? 0))
        .toList();
  }

  Future<void> refreshInbox() async {
    final owner = accountId;
    final response = await _api.getCore(Endpoints.chats);
    if (accountId != owner) return;
    _applyInbox(response);
    notifyListeners();
  }

  Future<ChatThread> openChatWith(Tutor tutor) async {
    final existing = chats.where((c) => c.peerId == tutor.userId).firstOrNull;
    if (existing != null) return existing;
    final result = await _api.postCore(Endpoints.chats, body: {
      'participantIds': [tutor.userId]
    });
    final thread = ChatThread(
        id: result['data']['id'],
        peerId: tutor.userId,
        name: tutor.name,
        subtitle: tutor.subjects.join(', '),
        color: tutor.avatarColor,
        messages: []);
    chats.insert(0, thread);
    notifyListeners();
    return thread;
  }

  Future<void> refreshMessages(ChatThread thread) async {
    final path = '/conversations/${thread.id}';
    final response = await _api.getCore('$path/messages');
    thread.messages
      ..clear()
      ..addAll(_dataList(response).reversed.map((row) => ChatMessage(
          text: row['content'],
          time: DateTime.parse(row['createdAt']).toLocal(),
          isMe: row['senderId'] == accountId)));
    await _api.postCore('$path/read', body: {});
    thread.unread = 0;
    notifyListeners();
  }

  Future<void> sendMessage(ChatThread thread, String text) async {
    await _api.postCore('/conversations/${thread.id}/messages',
        body: {'content': text});
  }

  int get unreadChats => chats.fold(0, (sum, c) => sum + c.unread);

  // ======================================================
  // Tutor content + mentor review
  // ======================================================

  List<Submission> get mySubmissions =>
      submissions.where((s) => s.tutorName == name).toList();

  List<Submission> get pendingReviews =>
      submissions.where((s) => s.status == ReviewStatus.pending).toList();

  List<Submission> get reviewedSubmissions =>
      submissions.where((s) => s.status != ReviewStatus.pending).toList();

  Future<String?> submitForReview({
    required String title,
    required String subject,
    required String description,
    required List<Lesson> lessons,
  }) async {
    try {
      await _api.postCore('/mentor/submit-course', body: {
        'title': title,
        'subject': subject,
        'price': 0,
        'description': description,
        'lessons': [
          for (final lesson in lessons)
            {
              'title': lesson.title,
              'content': lesson.body,
              if (lesson.videoUrl != null) 'videoUrl': lesson.videoUrl,
            },
        ],
      });
      await loadHome();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<String?> reviewSubmission(
    Submission s, {
    required bool approve,
    String? feedback,
  }) async {
    try {
      await _api.patchCore(
        '/mentor/${s.id}/${approve ? 'approve' : 'reject'}',
        body: {'feedback': feedback?.trim() ?? ''},
      );
      await loadHome();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  Future<String?> publishSubmission(Submission submission) async {
    if (submission.contentId.isEmpty) return 'Course details are unavailable';
    try {
      await _api.postCore('/mentor/COURSE/${submission.contentId}/publish');
      await loadHome();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  // ======================================================
  // Wallet / earnings
  // ======================================================

  void topUpWallet(double amount) {
    walletBalance += amount;
    transactions.insert(
      0,
      PaymentTransaction(
        id: 'p${DateTime.now().millisecondsSinceEpoch}',
        title: 'Wallet top-up',
        amount: amount,
        date: DateTime.now(),
        isCredit: true,
        method: 'UPI',
      ),
    );
    notifyListeners();
  }

  void requestPayout(double amount) {
    tutorBalance -= amount;
    earnings.insert(
      0,
      PaymentTransaction(
        id: 'e${DateTime.now().millisecondsSinceEpoch}',
        title: 'Payout to bank',
        amount: amount,
        date: DateTime.now(),
        isCredit: false,
        method: 'Payout',
      ),
    );
    notifyListeners();
  }

  // ======================================================
  // Notifications
  // ======================================================

  int get unreadNotifications => notifications.where((n) => !n.read).length;

  Future<void> markAllNotificationsRead() async {
    await _api.postCore('/notifications/read-all', body: {});
    for (final n in notifications) {
      n.read = true;
    }
    notifyListeners();
  }

  Future<String?> markNotificationRead(AppNotification notification) async {
    if (notification.read) return null;
    if (notification.id.isEmpty) {
      return 'Notification details are unavailable';
    }
    try {
      await _api.patchCore('/notifications/${notification.id}/read', body: {});
      notification.read = true;
      notifyListeners();
      return null;
    } on ApiException catch (error) {
      return error.message;
    }
  }

  void _notify(String title, String body, IconData icon) {
    notifications.insert(
      0,
      AppNotification(
          title: title, body: body, icon: icon, time: DateTime.now()),
    );
  }

  List<Map<String, dynamic>> _dataList(Map<String, dynamic> response) {
    final value = response['data'];
    return value is List
        ? value.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
  }

  List<Tutor> _mapTutors(Map<String, dynamic> response) {
    return _dataList(response)
        .map((item) {
          final first = item['firstName']?.toString() ?? '';
          final last = item['lastName']?.toString() ?? '';
          return Tutor(
            userId: item['userId']?.toString() ?? '',
            avatarUrl: item['avatarUrl']?.toString(),
            id: item['tutorId']?.toString() ?? '',
            name: '$first $last'.trim(),
            institution: '',
            subjects: (item['subjects'] as List<dynamic>?)
                    ?.whereType<String>()
                    .toList() ??
                const [],
            rating: _asDouble(item['averageRating'] ?? item['avgRating']),
            reviews: _asInt(item['totalReviews'] ?? item['reviewCount']),
            sessionsTaught: 0,
            pricePerHour: _asDouble(item['hourlyRate']),
            bio: item['bio']?.toString() ?? '',
            tier: tier,
            avatarColor: Colors.blue,
            online: false,
          );
        })
        .where((tutor) => tutor.id.isNotEmpty)
        .toList();
  }

  List<Course> _mapCourses(Map<String, dynamic> response) {
    return _dataList(response)
        .map((item) {
          final tutor = item['tutor'] as Map<String, dynamic>?;
          final tutorUser = tutor?['user'] as Map<String, dynamic>?;
          return Course(
            id: item['id']?.toString() ?? '',
            title: item['title']?.toString() ?? '',
            tutorId: item['tutorId']?.toString() ?? '',
            tutorName:
                '${tutorUser?['firstName'] ?? ''} ${tutorUser?['lastName'] ?? ''}'
                    .trim(),
            subject: item['subject']?.toString() ?? '',
            type: CourseType.text,
            price: _asDouble(item['price']),
            rating: 0,
            students: 0,
            description: item['description']?.toString() ?? '',
            lessons: const [],
            tier: tier,
            color: Colors.blue,
            icon: Icons.menu_book_outlined,
          );
        })
        .where((course) => course.id.isNotEmpty)
        .toList();
  }

  List<Submission> _mapSubmissions(Map<String, dynamic> response) {
    final value = response['data'];
    final rows = value is List
        ? value.whereType<Map<String, dynamic>>().toList()
        : value is Map<String, dynamic> && value['reviews'] is List
            ? (value['reviews'] as List)
                .whereType<Map<String, dynamic>>()
                .toList()
            : <Map<String, dynamic>>[];
    return rows
        .where((row) => row['contentType'] == 'COURSE')
        .map((row) {
          final rawLessons = row['lessons'];
          final lessonDetails = rawLessons is List
              ? rawLessons.whereType<Map>().map((lesson) {
                  return Lesson(
                    id: lesson['id']?.toString() ?? '',
                    title: lesson['title']?.toString() ?? '',
                    body: lesson['content']?.toString() ?? '',
                    videoUrl: lesson['videoUrl']?.toString(),
                    duration: '',
                  );
                }).toList()
              : <Lesson>[];
          final submittedAt =
              DateTime.tryParse(row['createdAt']?.toString() ?? '');
          final status = switch (row['status']?.toString()) {
            'APPROVED' => ReviewStatus.approved,
            'REJECTED' => ReviewStatus.rejected,
            'PENDING_REVIEW' => ReviewStatus.pending,
            _ => ReviewStatus.draft,
          };
          return Submission(
            id: row['id']?.toString() ?? '',
            contentId: row['contentId']?.toString() ?? '',
            title: row['contentTitle']?.toString() ?? 'Untitled course',
            tutorName: row['tutorName']?.toString() ?? '',
            subject: row['subject']?.toString() ?? '',
            type: lessonDetails.any((lesson) => lesson.videoUrl != null)
                ? CourseType.video
                : CourseType.text,
            price: _asDouble(row['price']),
            description: row['contentDescription']?.toString() ?? '',
            lessonTitles: lessonDetails.map((lesson) => lesson.title).toList(),
            lessonDetails: lessonDetails,
            tier: row['ageTier']?.toString().toUpperCase() == 'SCHOOL'
                ? AgeTier.school
                : AgeTier.college,
            submittedAt: submittedAt?.toLocal() ?? DateTime.now(),
            status: status,
            feedback: row['feedback']?.toString(),
            published: row['published'] == true,
          );
        })
        .where((submission) => submission.id.isNotEmpty)
        .toList();
  }

  List<Session> _mapSessions(Map<String, dynamic> response) {
    return _dataList(response)
        .map((item) {
          final status = item['status']?.toString() == 'COMPLETED'
              ? SessionStatus.completed
              : item['status']?.toString() == 'CANCELLED'
                  ? SessionStatus.cancelled
                  : SessionStatus.upcoming;
          return Session(
            id: item['id']?.toString() ?? '',
            title: item['title']?.toString() ?? '',
            tutorName: item['tutorName']?.toString() ?? '',
            subject: item['subject']?.toString() ?? '',
            type: item['sessionType']?.toString() == 'GROUP'
                ? SessionType.group
                : SessionType.oneToOne,
            dateTime: DateTime.tryParse(item['scheduledAt']?.toString() ?? '')
                    ?.toLocal() ??
                DateTime.now(),
            durationMinutes: _asInt(item['durationMinutes']),
            participants: _asInt(item['maxParticipants'], 1),
            status: status,
            price: _asDouble(item['price']),
          );
        })
        .where((session) => session.id.isNotEmpty)
        .toList();
  }

  void _mapNotifications(Map<String, dynamic> response) {
    notifications
      ..clear()
      ..addAll(_dataList(response).map((item) => AppNotification(
            id: item['id']?.toString() ?? '',
            title: item['title']?.toString() ?? 'Notification',
            body: item['body']?.toString() ?? '',
            icon: Icons.notifications_outlined,
            time: DateTime.tryParse(item['createdAt']?.toString() ?? '') ??
                DateTime.now(),
            read: item['isRead'] == true,
          )));
  }
}

/// Makes [AppState] available to the whole widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({
    super.key,
    required AppState super.notifier,
    required super.child,
  });

  /// Read the state AND rebuild when it changes (use inside build()).
  static AppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }

  /// Read the state WITHOUT listening (use inside callbacks like onPressed).
  static AppState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }
}

/// The API sends Prisma Decimal fields (price, hourlyRate, ratings) as
/// strings like "39.99", so accept both numbers and numeric strings.
double _asDouble(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}

int _asInt(dynamic v, [int fallback = 0]) {
  if (v is num) return v.toInt();
  if (v is String) {
    return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  }
  return fallback;
}
