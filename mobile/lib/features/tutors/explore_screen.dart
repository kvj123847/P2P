import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/cards.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../content/course_details_screen.dart';
import 'tutor_profile_screen.dart';

/// Find Tutors + Content Library with search and filters.
class ExploreScreen extends StatefulWidget {
  final String? initialSubject;
  final int initialTab;

  const ExploreScreen({super.key, this.initialSubject, this.initialTab = 0});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _search = TextEditingController();
  String? _subject;
  bool _freeOnly = false;
  String _sort = 'Top rated';

  @override
  void initState() {
    super.initState();
    _subject = widget.initialSubject;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matchesQuery(String text) =>
      text.toLowerCase().contains(_search.text.trim().toLowerCase());

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final subjects = <String>{
      for (final tutor in state.visibleTutors) ...tutor.subjects,
      for (final course in state.visibleCourses)
        if (course.subject.isNotEmpty) course.subject,
    }.toList()
      ..sort();

    var tutors = state.visibleTutors.where((t) {
      final q = _matchesQuery(t.name) || t.subjects.any(_matchesQuery);
      final s = _subject == null || t.subjects.contains(_subject);
      final f = !_freeOnly || t.pricePerHour == 0;
      return q && s && f;
    }).toList();

    var courses = state.visibleCourses.where((c) {
      final q = _matchesQuery(c.title) ||
          _matchesQuery(c.tutorName) ||
          _matchesQuery(c.subject);
      final s = _subject == null || c.subject == _subject;
      final f = !_freeOnly || c.isFree;
      return q && s && f;
    }).toList();

    if (_sort == 'Top rated') {
      tutors.sort((a, b) => b.rating.compareTo(a.rating));
      courses.sort((a, b) => b.rating.compareTo(a.rating));
    } else {
      tutors.sort((a, b) => a.pricePerHour.compareTo(b.pricePerHour));
      courses.sort((a, b) => a.price.compareTo(b.price));
    }

    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Explore',
              style: Theme.of(context).textTheme.headlineMedium),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search by name or subject',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_search.text.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                        ),
                      IconButton(
                        tooltip: 'Open filters',
                        icon: const Icon(Icons.tune),
                        onPressed: _openFilters,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            TabBar(
              tabs: [
                Tab(text: 'Mentors (${tutors.length})'),
                Tab(text: 'Courses (${courses.length})'),
              ],
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                children: [
                  _chip('All', _subject == null,
                      () => setState(() => _subject = null)),
                  for (final s in subjects)
                    _chip(s, _subject == s, () => setState(() => _subject = s)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined,
                      size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Showing ${state.tier.short.toLowerCase()} tier only',
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ),
                  DropdownButton<String>(
                    value: _sort,
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600),
                    items: const [
                      DropdownMenuItem(
                          value: 'Top rated', child: Text('Top rated')),
                      DropdownMenuItem(
                          value: 'Lowest price', child: Text('Lowest price')),
                    ],
                    onChanged: (v) => setState(() => _sort = v ?? _sort),
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  tutors.isEmpty
                      ? SingleChildScrollView(
                          child: EmptyState(
                              icon: Icons.person_search,
                              title: 'No mentors found',
                              message: 'Try another name or subject.',
                              actionLabel: _search.text.isNotEmpty ||
                                      _subject != null ||
                                      _freeOnly
                                  ? 'Clear search and filters'
                                  : null,
                              onAction: _clearSearch))
                      : ListView.separated(
                          key: const PageStorageKey('tutor-results'),
                          padding: const EdgeInsets.all(16),
                          itemCount: tutors.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) => TutorCard(
                            tutor: tutors[i],
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      TutorProfileScreen(tutor: tutors[i])),
                            ),
                          ),
                        ),
                  courses.isEmpty
                      ? SingleChildScrollView(
                          child: EmptyState(
                              icon: Icons.menu_book,
                              title: 'No courses found',
                              message: 'Try another name or subject.',
                              actionLabel: _search.text.isNotEmpty ||
                                      _subject != null ||
                                      _freeOnly
                                  ? 'Clear search and filters'
                                  : null,
                              onAction: _clearSearch))
                      : ListView.separated(
                          key: const PageStorageKey('course-results'),
                          padding: const EdgeInsets.all(16),
                          itemCount: courses.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (_, i) => CourseListTile(
                            course: courses[i],
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      CourseDetailsScreen(course: courses[i])),
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }

  void _clearSearch() => setState(() {
        _subject = null;
        _freeOnly = false;
        _search.clear();
      });

  void _openFilters() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          void update(VoidCallback fn) {
            setSheet(fn);
            setState(() {});
          }

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Filters',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Free only'),
                  value: _freeOnly,
                  onChanged: (v) => update(() => _freeOnly = v),
                ),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => update(() {
                        _subject = null;
                        _freeOnly = false;
                      }),
                      child: const Text('Clear filters'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
