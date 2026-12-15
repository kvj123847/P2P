import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../models/models.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/constants/app_colors.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../authentication/login_screen.dart';
import '../mentor/mentor_dashboard.dart';

enum _Section { classes, notes, mentors, students }

class WorkspaceLinks extends StatelessWidget {
  const WorkspaceLinks({super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: LayoutBuilder(builder: (context, box) {
          final sideBySide = box.maxWidth >= 300 &&
              MediaQuery.textScalerOf(context).scale(14) < 24;
          final width = sideBySide ? (box.maxWidth - 12) / 2 : box.maxWidth;
          return Wrap(spacing: 12, runSpacing: 8, children: [
            for (final item in [
              (Icons.calendar_month, 'Classes', false),
              (Icons.description_outlined, 'Study notes', true)
            ])
              SizedBox(
                  width: width,
                  child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          backgroundColor: AppColors.surface),
                      icon: Icon(item.$1),
                      label: Text(item.$2),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) =>
                                  WorkspaceScreen(startWithNotes: item.$3))))),
          ]);
        }),
      );
}

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key, this.startWithNotes = false});
  final bool startWithNotes;
  @override
  State<WorkspaceScreen> createState() => _WorkspaceState();
}

typedef _Row = Map<String, dynamic>;

class _WorkspaceState extends State<WorkspaceScreen> {
  final api = ApiClient();
  late _Section section =
      widget.startWithNotes ? _Section.notes : _Section.classes;
  late Future<List<_Row>> rows = query();
  bool busy = false;
  Future<List<_Row>> query([_Section? target]) async {
    final value = await api.getCore('/workspace/${(target ?? section).name}');
    return (value['data'] as List).cast<_Row>();
  }

  void reload() => setState(() => rows = query());
  void message(String value) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(value)));
  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
      if (mounted) reload();
    } catch (e) {
      if (mounted) {
        message(e is ApiException
            ? e.message
            : e is FormatException
                ? e.message
                : 'This action could not be completed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<bool> confirm(String prompt) async =>
      await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(title: Text(prompt), actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx, false),
                    child: const Text('Back')),
                FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Confirm'))
              ])) ??
      false;

  Future<void> editClass([_Row? row]) async {
    final admin = AppScope.read(context).role == UserRole.admin;
    final mentors =
        admin && row == null ? await query(_Section.mentors) : <_Row>[];
    if (!mounted) return;
    if (admin && row == null && mentors.isEmpty) {
      message('Add a mentor first.');
      return;
    }
    final result = await showDialog<_Row>(
        context: context,
        builder: (_) => _ClassForm(row: row, mentors: mentors));
    if (result == null) return;
    if (row == null) {
      await api.postCore('/workspace/classes', body: result);
    } else {
      await api.patchCore('/workspace/classes/${row['id']}', body: result);
    }
  }

  Future<void> editMentor([_Row? row]) async {
    final result = await showDialog<_Row>(
        context: context, builder: (_) => _MentorForm(row: row));
    if (result == null) return;
    if (row == null) {
      await api.postCore('/workspace/mentors', body: result);
    } else {
      await api.patchCore('/workspace/mentors/${row['userId']}', body: result);
    }
  }

  Future<void> upload() async {
    final files = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'txt', 'md'],
        withData: true);
    if (files == null) return;
    final f = files.files.single;
    if (f.bytes == null || f.size > 2097152 || f.size == 0) {
      throw const FormatException('Choose a PDF or text file under 2 MB.');
    }
    await api.postCore('/workspace/notes', body: {
      'title': f.name,
      'filename': f.name,
      'base64': base64Encode(f.bytes!)
    });
  }

  Future<void> download(_Row row) async {
    final n = (await api.getCore('/workspace/notes/${row['id']}'))['data'];
    final bytes = base64Decode(n['base64']);
    final path = await FilePicker.platform
        .saveFile(fileName: n['filename'], bytes: bytes);
    if (!kIsWeb &&
        path != null &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      await File(path).writeAsBytes(bytes);
    }
  }

  Future<void> remove(String path, String prompt) async {
    if (await confirm(prompt)) await api.deleteCore(path);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final admin = state.role == UserRole.admin;
    final teaching = admin || state.role.canTeach;
    final sections = [
      _Section.classes,
      _Section.notes,
      if (admin) ...[_Section.mentors, _Section.students]
    ];
    const labels = {
      _Section.classes: 'Classes',
      _Section.notes: 'Study notes',
      _Section.mentors: 'Mentors',
      _Section.students: 'Students'
    };
    return Scaffold(
        appBar: AppBar(
            title: Text(admin ? 'Administration' : labels[section]!),
            actions: [
              IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                  onPressed: busy ? null : reload),
              if (admin)
                PopupMenuButton<String>(
                    onSelected: (v) async {
                      if (v == 'review') {
                        await state.loadHome();
                        if (context.mounted) {
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) => const MentorDashboard()));
                        }
                        return;
                      }
                      await state.logout();
                      if (context.mounted) {
                        Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                                builder: (_) => const LoginScreen()),
                            (_) => false);
                      }
                    },
                    itemBuilder: (_) => const [
                          PopupMenuItem(
                              value: 'review', child: Text('Review content')),
                          PopupMenuItem(
                              value: 'logout', child: Text('Sign out'))
                        ])
            ]),
        body: SafeArea(
            child: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(children: [
                      SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            for (final s in sections)
                              Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                      label: Text(labels[s]!),
                                      selected: s == section,
                                      onSelected: busy
                                          ? null
                                          : (_) => setState(() {
                                                section = s;
                                                rows = query();
                                              })))
                          ])),
                      if (section == _Section.classes && teaching ||
                          section == _Section.notes ||
                          section == _Section.mentors)
                        Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.icon(
                                    icon: const Icon(Icons.add),
                                    onPressed: busy
                                        ? null
                                        : () => run(section == _Section.notes
                                            ? upload
                                            : section == _Section.mentors
                                                ? () => editMentor()
                                                : () => editClass()),
                                    label: Text(section == _Section.notes
                                        ? 'Upload notes'
                                        : section == _Section.mentors
                                            ? 'Add mentor'
                                            : 'Schedule class')))),
                      Expanded(
                          child: FutureBuilder<List<_Row>>(
                              future: rows,
                              builder: (context, snap) {
                                if (snap.connectionState !=
                                    ConnectionState.done) {
                                  return const Center(
                                      child: CircularProgressIndicator());
                                }
                                if (snap.hasError) {
                                  return Center(
                                      child: SingleChildScrollView(
                                          child: EmptyState(
                                              icon: Icons.cloud_off_outlined,
                                              title:
                                                  'Could not load ${labels[section]!.toLowerCase()}',
                                              message:
                                                  'Check your connection and try again.',
                                              actionLabel: 'Try again',
                                              onAction: reload)));
                                }
                                final items = snap.data ?? [];
                                if (items.isEmpty) {
                                  final (icon, hint) = switch (section) {
                                    _Section.classes => (
                                        Icons.calendar_today_outlined,
                                        admin
                                            ? 'Add a mentor, then schedule a class here.'
                                            : teaching
                                                ? 'Schedule your first class and submit it for review.'
                                                : 'Approved classes for your age group will appear here.'
                                      ),
                                    _Section.notes => (
                                        Icons.description_outlined,
                                        'Share a PDF, text or Markdown file up to 2 MB.'
                                      ),
                                    _Section.mentors => (
                                        Icons.school_outlined,
                                        'Add a mentor to give them access to their teaching dashboard.'
                                      ),
                                    _Section.students => (
                                        Icons.people_outline,
                                        'Students appear here after they create an account.'
                                      ),
                                  };
                                  return Center(
                                      child: SingleChildScrollView(
                                          child: EmptyState(
                                              icon: icon,
                                              title:
                                                  'No ${labels[section]!.toLowerCase()} yet',
                                              message: hint)));
                                }
                                return ListView.builder(
                                    padding: const EdgeInsets.all(16),
                                    itemCount: items.length,
                                    itemBuilder: (_, i) {
                                      final r = items[i];
                                      final actions = <Widget>[];
                                      void action(String label,
                                              Future<void> Function() work) =>
                                          actions.add(TextButton(
                                              onPressed:
                                                  busy ? null : () => run(work),
                                              child: Text(label)));
                                      String title, detail;
                                      switch (section) {
                                        case _Section.notes:
                                          title = r['title'];
                                          detail =
                                              'Shared by ${_name(r['author'])}';
                                          action('Download', () => download(r));
                                          if (admin ||
                                              state.accountId ==
                                                  r['authorId']) {
                                            action(
                                                'Remove',
                                                () => remove(
                                                    '/workspace/notes/${r['id']}',
                                                    'Remove this note?'));
                                          }
                                        case _Section.mentors:
                                          title = _name(r['user']);
                                          detail =
                                              '${r['user']['email']} · ${(r['subjects'] as List).join(', ')}';
                                          action('Edit', () => editMentor(r));
                                          action(
                                              'Remove',
                                              () => remove(
                                                  '/workspace/mentors/${r['userId']}',
                                                  'Remove this mentor’s access?'));
                                        case _Section.students:
                                          title = _name(r);
                                          detail =
                                              '${r['email']} · ${_status(r['accountStatus'])}';
                                          final active =
                                              r['accountStatus'] == 'ACTIVE';
                                          action(
                                              active ? 'Suspend' : 'Activate',
                                              () async {
                                            if (await confirm(
                                                'Change this student’s access?')) {
                                              await api.patchCore(
                                                  '/users/admin/${r['id']}/status',
                                                  body: {
                                                    'status': active
                                                        ? 'SUSPENDED'
                                                        : 'ACTIVE'
                                                  });
                                            }
                                          });
                                        case _Section.classes:
                                          title = r['title'];
                                          final date =
                                              DateTime.parse(r['scheduledAt'])
                                                  .toLocal();
                                          final pending =
                                              (r['contentReviews'] as List).any(
                                                  (v) =>
                                                      v['status'] ==
                                                      'PENDING_REVIEW');
                                          detail =
                                              '${r['subject']} · ${_name(r['tutor']['user'])}\n${MaterialLocalizations.of(context).formatMediumDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)} · ${r['durationMinutes']} min\n${r['status'] == 'SCHEDULED' && pending ? 'Awaiting review' : _status(r['status'])}';
                                          if (r['status'] == 'SCHEDULED' &&
                                              date.isAfter(DateTime.now())) {
                                            if (teaching) {
                                              action('Edit time or details',
                                                  () => editClass(r));
                                              action(
                                                  'Cancel class',
                                                  () => remove(
                                                      '/workspace/classes/${r['id']}',
                                                      'Cancel this class and its bookings?'));
                                              if (admin && pending) {
                                                action('Approve', () async {
                                                  await api.postCore(
                                                      '/workspace/classes/${r['id']}/approve');
                                                });
                                              }
                                            } else {
                                              if (state.sessions.any((s) =>
                                                  s.id == r['id'] &&
                                                  s.status ==
                                                      SessionStatus.upcoming)) {
                                                actions.add(const Chip(
                                                    avatar: Icon(
                                                        Icons
                                                            .check_circle_outline,
                                                        size: 18),
                                                    label: Text('Booked')));
                                              } else {
                                                action('Book class', () async {
                                                  if (await confirm(
                                                      'Book $title?')) {
                                                    await api.postCore(
                                                        '/sessions/${r['id']}/book');
                                                    await state.loadHome();
                                                    if (mounted) {
                                                      message(
                                                          'Booking confirmed. See Sessions.');
                                                    }
                                                  }
                                                });
                                              }
                                            }
                                          }
                                      }
                                      return Card(
                                          child: Padding(
                                              padding: const EdgeInsets.all(16),
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(title,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .titleLarge),
                                                    const SizedBox(height: 6),
                                                    Text(detail,
                                                        style: const TextStyle(
                                                            color: AppColors
                                                                .textSecondary,
                                                            height: 1.45)),
                                                    Wrap(children: actions)
                                                  ])));
                                    });
                              })),
                    ])))));
  }
}

String _status(String value) => value.isEmpty
    ? ''
    : value[0] + value.substring(1).toLowerCase().replaceAll('_', ' ');

String _name(dynamic u) =>
    [u['firstName'], u['lastName']].whereType<String>().join(' ');

class _ClassForm extends StatefulWidget {
  const _ClassForm({this.row, required this.mentors});
  final _Row? row;
  final List<_Row> mentors;
  @override
  State<_ClassForm> createState() => _ClassFormState();
}

class _ClassFormState extends State<_ClassForm> {
  final key = GlobalKey<FormState>();
  late String title = widget.row?['title'] ?? '',
      subject = widget.row?['subject'] ?? '';
  String? timeError;
  late int duration = widget.row?['durationMinutes'] ?? 60;
  late DateTime start = widget.row == null
      ? DateTime.now().add(const Duration(days: 1))
      : DateTime.parse(widget.row!['scheduledAt']).toLocal();
  late String? mentor = widget.mentors.firstOrNull?['userId'];
  @override
  Widget build(BuildContext context) => AlertDialog(
          title: Text(widget.row == null ? 'Schedule a class' : 'Edit class'),
          content: SingleChildScrollView(
              child: Form(
                  key: key,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (widget.mentors.isNotEmpty)
                      DropdownButtonFormField<String>(
                          value: mentor,
                          decoration:
                              const InputDecoration(labelText: 'Mentor'),
                          items: [
                            for (final m in widget.mentors)
                              DropdownMenuItem(
                                  value: m['userId'] as String,
                                  child: Text(_name(m['user'])))
                          ],
                          onChanged: (v) => setState(() => mentor = v)),
                    TextFormField(
                        initialValue: title,
                        decoration:
                            const InputDecoration(labelText: 'Class title'),
                        validator: (v) => (v ?? '').trim().length < 3
                            ? 'Use at least 3 characters'
                            : null,
                        onChanged: (v) => title = v),
                    TextFormField(
                        initialValue: subject,
                        decoration: const InputDecoration(labelText: 'Subject'),
                        validator: (v) => (v ?? '').trim().length < 2
                            ? 'Enter the subject'
                            : null,
                        onChanged: (v) => subject = v),
                    TextFormField(
                        initialValue: '$duration',
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Duration in minutes'),
                        validator: (v) => duration < 15 || duration > 180
                            ? 'Choose 15 to 180 minutes'
                            : null,
                        onChanged: (v) => duration = int.tryParse(v) ?? 0),
                    if (timeError != null)
                      Text(timeError!,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    TextButton.icon(
                        icon: const Icon(Icons.event),
                        label: Text(
                            '${MaterialLocalizations.of(context).formatMediumDate(start)} · ${TimeOfDay.fromDateTime(start).format(context)}'),
                        onPressed: () async {
                          final now = DateTime.now();
                          final day = await showDatePicker(
                              context: context,
                              initialDate: start.isBefore(now) ? now : start,
                              firstDate: DateUtils.dateOnly(now),
                              lastDate: DateTime(now.year + 10));
                          if (day == null || !context.mounted) return;
                          final time = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.fromDateTime(start));
                          if (time != null && mounted) {
                            setState(() {
                              start = DateTime(day.year, day.month, day.day,
                                  time.hour, time.minute);
                              timeError = null;
                            });
                          }
                        }),
                  ]))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back')),
            FilledButton(
                onPressed: () {
                  if (!start.isAfter(DateTime.now())) {
                    setState(
                        () => timeError = 'Choose a future date and time.');
                    return;
                  }
                  if (key.currentState!.validate()) {
                    Navigator.pop(context, {
                      'title': title,
                      'subject': subject,
                      'durationMinutes': duration,
                      'scheduledAt': start.toUtc().toIso8601String(),
                      if (mentor != null) 'mentorId': mentor
                    });
                  }
                },
                child: const Text('Save'))
          ]);
}

class _MentorForm extends StatefulWidget {
  const _MentorForm({this.row});
  final _Row? row;
  @override
  State<_MentorForm> createState() => _MentorFormState();
}

class _MentorFormState extends State<_MentorForm> {
  final key = GlobalKey<FormState>();
  late final values = <String, String>{
    'firstName': widget.row?['user']['firstName'] ?? '',
    'lastName': widget.row?['user']['lastName'] ?? '',
    'bio': widget.row?['bio'] ?? '',
    'subjects': (widget.row?['subjects'] as List? ?? []).join(', '),
    'email': '',
    'password': ''
  };
  String tier = 'COLLEGE';
  @override
  Widget build(BuildContext context) => AlertDialog(
          title: Text(widget.row == null ? 'Add mentor' : 'Edit mentor'),
          content: SingleChildScrollView(
              child: Form(
                  key: key,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    for (final k in [
                      'firstName',
                      'lastName',
                      'bio',
                      'subjects',
                      if (widget.row == null) ...['email', 'password']
                    ])
                      TextFormField(
                          initialValue: values[k],
                          obscureText: k == 'password',
                          keyboardType: k == 'email'
                              ? TextInputType.emailAddress
                              : TextInputType.text,
                          decoration: InputDecoration(
                              labelText: {
                            'firstName': 'First name',
                            'lastName': 'Last name',
                            'bio': 'Bio',
                            'subjects': 'Subjects (comma separated)',
                            'email': 'Login email',
                            'password': 'Initial password'
                          }[k]),
                          onChanged: (v) => values[k] = v,
                          validator: (v) => k == 'email' &&
                                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                      .hasMatch((v ?? '').trim())
                              ? 'Enter a valid email address'
                              : k == 'password' && (v ?? '').length < 10
                                  ? 'Use at least 10 characters'
                                  : !['bio', 'subjects'].contains(k) &&
                                          (v ?? '').trim().isEmpty
                                      ? 'Required'
                                      : null),
                    if (widget.row == null)
                      DropdownButtonFormField<String>(
                          value: tier,
                          decoration:
                              const InputDecoration(labelText: 'Age group'),
                          items: const [
                            DropdownMenuItem(
                                value: 'SCHOOL', child: Text('School')),
                            DropdownMenuItem(
                                value: 'COLLEGE', child: Text('College'))
                          ],
                          onChanged: (v) => tier = v!),
                  ]))),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Back')),
            FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) {
                    Navigator.pop(context, {
                      ...values,
                      'subjects': values['subjects']!
                          .split(',')
                          .map((s) => s.trim())
                          .where((s) => s.isNotEmpty)
                          .toList(),
                      'ageTier': tier
                    });
                  }
                },
                child: const Text('Save'))
          ]);
}
