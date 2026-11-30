import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../mock_data/mock_data.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';

/// Tutor creates a text / video course and submits it for mentor review.
class ContentUploadScreen extends StatefulWidget {
  const ContentUploadScreen({super.key});

  @override
  State<ContentUploadScreen> createState() => _ContentUploadScreenState();
}

class _ContentUploadScreenState extends State<ContentUploadScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _lessonTitle = TextEditingController();
  final _lessonContent = TextEditingController();
  final _videoUrl = TextEditingController();
  CourseType _type = CourseType.text;
  String _subject = MockData.subjects.first;
  final List<Lesson> _lessons = [];
  bool _submitting = false;

  @override
  void dispose() {
    for (final c in [_title, _desc, _lessonTitle, _lessonContent, _videoUrl]) {
      c.dispose();
    }
    super.dispose();
  }

  void _addLesson() {
    final title = _lessonTitle.text.trim();
    final content = _lessonContent.text.trim();
    final videoUrl = _videoUrl.text.trim();
    if (title.isEmpty || content.isEmpty) {
      showSnack(context, 'Add a lesson title and its content');
      return;
    }
    if (_type == CourseType.video) {
      final uri = Uri.tryParse(videoUrl);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        showSnack(context, 'Enter a publicly accessible HTTPS video URL');
        return;
      }
    }
    setState(() {
      _lessons.add(Lesson(
        title: title,
        body: content,
        videoUrl: _type == CourseType.video ? videoUrl : null,
        duration: '',
      ));
    });
    _lessonTitle.clear();
    _lessonContent.clear();
    _videoUrl.clear();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!_formKey.currentState!.validate()) return;
    if (_lessons.isEmpty) {
      showSnack(context, 'Add at least one lesson');
      return;
    }
    setState(() => _submitting = true);
    final error = await AppScope.read(context).submitForReview(
      title: _title.text.trim(),
      subject: _subject,
      description: _desc.text.trim(),
      lessons: List.of(_lessons),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (error != null) {
      showSnack(context, error);
      return;
    }
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        icon:
            const Icon(Icons.hourglass_top, color: AppColors.warning, size: 40),
        title: const Text('Submitted for review'),
        content: const Text(
          'A mentor will review your course for accuracy and quality. '
          'You\'ll be notified when it is approved or if changes are needed.',
          textAlign: TextAlign.center,
        ),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Course')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            // Workflow hint
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.mentor,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_user_outlined, color: Color(0xFF7C3AED)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Create → Submit → Mentor review → Live. '
                      'Only approved content is visible to learners.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: 'Course type'),
            SegmentedButton<CourseType>(
              segments: const [
                ButtonSegment(
                    value: CourseType.video,
                    label: Text('Recorded video'),
                    icon: Icon(Icons.videocam_outlined)),
                ButtonSegment(
                    value: CourseType.text,
                    label: Text('Text / notes'),
                    icon: Icon(Icons.article_outlined)),
              ],
              selected: {_type},
              onSelectionChanged: _lessons.isEmpty
                  ? (s) => setState(() => _type = s.first)
                  : null,
            ),
            const SizedBox(height: 20),
            CustomTextField(
              controller: _title,
              label: 'Course title',
              hint: 'e.g. Data Structures in C',
              validator: (v) => (v == null || v.trim().length < 5)
                  ? 'Title should be at least 5 characters'
                  : null,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: _desc,
              label: 'Description',
              hint: 'What will learners be able to do after this course?',
              maxLines: 4,
              validator: (v) => (v == null || v.trim().length < 20)
                  ? 'Write at least 20 characters'
                  : null,
            ),
            const SizedBox(height: 16),
            const Text('Subject',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _subject,
              items: MockData.subjects
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => setState(() => _subject = v ?? _subject),
            ),
            const SizedBox(height: 16),
            const AppCard(
              child: Text(
                  'Courses are free during the pilot. Paid publishing and media uploads are not available yet.'),
            ),
            const SizedBox(height: 20),
            SectionHeader(
                title:
                    _type == CourseType.video ? 'Video lessons' : 'Chapters'),
            TextField(
              controller: _lessonTitle,
              decoration: const InputDecoration(labelText: 'Lesson title'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _lessonContent,
              minLines: 3,
              maxLines: 8,
              decoration: InputDecoration(
                labelText: _type == CourseType.video
                    ? 'Lesson notes'
                    : 'Lesson content',
              ),
            ),
            if (_type == CourseType.video) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _videoUrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Public video URL (HTTPS)',
                  helperText:
                      'Paste a video link; this app does not upload video files.',
                ),
              ),
            ],
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _addLesson,
                icon: const Icon(Icons.add),
                label: const Text('Add lesson'),
              ),
            ),
            const SizedBox(height: 10),
            if (_lessons.isEmpty)
              const Text('No lessons added yet.',
                  style: TextStyle(color: AppColors.textSecondary))
            else
              ReorderableListView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: true,
                onReorder: (oldI, newI) {
                  setState(() {
                    if (newI > oldI) newI -= 1;
                    _lessons.insert(newI, _lessons.removeAt(oldI));
                  });
                },
                children: [
                  for (var i = 0; i < _lessons.length; i++)
                    Card(
                      key: ValueKey('${_lessons[i].title}_$i'),
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: ListTile(
                        leading:
                            CircleAvatar(radius: 14, child: Text('${i + 1}')),
                        title: Text(_lessons[i].title),
                        subtitle: Text(
                          _lessons[i].videoUrl ?? 'Text content added',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.error),
                          onPressed: () => setState(() {
                            _lessons.removeAt(i);
                          }),
                        ),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 28),
            PrimaryButton(
              label: 'SUBMIT FOR REVIEW',
              icon: Icons.send_rounded,
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
