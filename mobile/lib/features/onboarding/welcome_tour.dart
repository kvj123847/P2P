import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../dashboard/main_shell.dart';
import '../dashboard/dashboard_entrance.dart';

typedef _Chapter = ({
  String title,
  String detail,
  String screen,
  String action,
  IconData icon
});

const _discover = (
  title: 'Find your people.',
  detail:
      'In Explore, search for a subject. Open a mentor profile to see what they teach and what a session costs.',
  screen: 'Explore',
  action: 'Find a mentor',
  icon: Icons.travel_explore,
);
const _book = (
  title: 'Make time to learn.',
  detail:
      'Choose an available slot on the tutor’s profile. Review the time, duration and price before you confirm.',
  screen: 'Booking',
  action: 'Review booking',
  icon: Icons.calendar_month_outlined,
);
const _join = (
  title: 'Meet in Sessions.',
  detail:
      'Open Sessions to find your booking. When it’s time, open the session to join your mentor.',
  screen: 'Sessions',
  action: 'Upcoming sessions',
  icon: Icons.videocam_outlined,
);
const _create = (
  title: 'Build your first course.',
  detail:
      'On your teaching dashboard, choose Create a course. Add a subject and your lessons, then submit them for mentor review.',
  screen: 'Teaching',
  action: 'Create a course',
  icon: Icons.auto_stories_outlined,
);
const _review = (
  title: 'Take it from draft to live.',
  detail:
      'Check Review Status on Home for mentor feedback. Once your course is approved, choose Publish course.',
  screen: 'Review Status',
  action: 'Publish course',
  icon: Icons.task_alt,
);
const _both = (
  title: 'Switch sides on Home.',
  detail:
      'Use Learning to find tutors and book sessions. Switch to Teaching to create a course and follow its review.',
  screen: 'Home',
  action: 'Learning  /  Teaching',
  icon: Icons.swap_horiz,
);

class WelcomeTour extends StatefulWidget {
  const WelcomeTour({super.key, required this.role, this.replay = false});
  final bool replay;
  final UserRole role;

  @override
  State<WelcomeTour> createState() => _WelcomeTourState();
}

class _WelcomeTourState extends State<WelcomeTour> {
  final controller = PageController();
  int current = 0;
  bool leaving = false;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> finish() async {
    if (leaving) return;
    leaving = true;
    if (widget.replay) {
      Navigator.pop(context);
      return;
    }
    try {
      await AppScope.read(context).finishWelcomeTour();
    } catch (_) {
      leaving = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content:
                Text('Could not save tour completion. Please try again.')));
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(dashboardEntrance(context, const MainShell()));
  }

  @override
  Widget build(BuildContext context) {
    final chapters = switch (widget.role) {
      UserRole.tutor => [_create, _review],
      UserRole.both => [_both, _discover, _book, _join, _create, _review],
      _ => [_discover, _book, _join],
    };
    final still = MediaQuery.disableAnimationsOf(context);
    const ink = Color(0xffeef4ff);
    return Scaffold(
      backgroundColor: const Color(0xff091122),
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(children: [
                const Expanded(
                    child: Text('Welcome tour',
                        style: TextStyle(
                            color: ink, fontWeight: FontWeight.w600))),
                TextButton(
                    onPressed: finish,
                    child:
                        const Text('Skip tour', style: TextStyle(color: ink))),
              ])),
          Expanded(child: LayoutBuilder(builder: (context, box) {
            final largeText = MediaQuery.textScalerOf(context).scale(16) > 22;
            final compact = box.maxHeight < 420 || largeText;
            final stage = compact ? 0.0 : box.maxHeight * .50;
            return Stack(children: [
              PageView.builder(
                controller: controller,
                scrollDirection: Axis.vertical,
                allowImplicitScrolling: true,
                itemCount: chapters.length,
                onPageChanged: (i) => setState(() => current = i),
                itemBuilder: (_, i) {
                  final chapter = chapters[i];
                  final copy = Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (compact)
                              Icon(chapter.icon, color: _accent(i), size: 32),
                            Text(chapter.screen,
                                style: TextStyle(
                                    color: _accent(i),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 8),
                            Semantics(
                                header: true,
                                child: Text(chapter.title,
                                    style: TextStyle(
                                        color: ink,
                                        fontSize: compact ? 28 : 40,
                                        height: 1.04,
                                        fontWeight: FontWeight.w700))),
                            const SizedBox(height: 12),
                            Text(chapter.detail,
                                style: const TextStyle(
                                    color: Color(0xffbecbe1),
                                    fontSize: 17,
                                    height: 1.45)),
                          ]));
                  return Padding(
                      padding: EdgeInsets.only(top: stage),
                      child: Center(
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 620),
                              child: SingleChildScrollView(
                                  physics: compact
                                      ? null
                                      : const NeverScrollableScrollPhysics(),
                                  child: copy))));
                },
              ),
              if (!compact)
                Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: stage,
                    child: IgnorePointer(
                        child: ExcludeSemantics(
                            child: AnimatedBuilder(
                      animation: controller,
                      builder: (_, child) {
                        final frame = still || !controller.hasClients
                            ? current.toDouble()
                            : (controller.page ?? 0.0)
                                .clamp(0.0, chapters.length - 1.0)
                                .toDouble();
                        return _TourStage(chapters: chapters, frame: frame);
                      },
                    )))),
            ]);
          })),
          Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: Row(children: [
                Expanded(
                    child: Semantics(
                        label: 'Step ${current + 1} of ${chapters.length}',
                        child: ExcludeSemantics(
                            child: Text('${current + 1} / ${chapters.length}',
                                style: const TextStyle(color: ink))))),
                FilledButton.icon(
                    onPressed: () {
                      if (current == chapters.length - 1) {
                        finish();
                        return;
                      }
                      if (still) {
                        controller.jumpToPage(current + 1);
                        return;
                      }
                      controller.animateToPage(current + 1,
                          duration: const Duration(milliseconds: 580),
                          curve: Curves.easeInOutCubic);
                    },
                    icon: Icon(current == chapters.length - 1
                        ? Icons.arrow_forward
                        : Icons.arrow_downward),
                    label: Text(current == chapters.length - 1
                        ? (widget.replay ? 'Done' : 'Open Home')
                        : 'Next')),
              ])),
        ]),
      ))),
    );
  }
}

Color _accent(int i) =>
    const [Color(0xff83e5ff), Color(0xffc5b3ff), Color(0xff8ef2c8)][i % 3];

class _TourStage extends StatelessWidget {
  const _TourStage({required this.chapters, required this.frame});
  final List<_Chapter> chapters;
  final double frame;

  @override
  Widget build(BuildContext context) {
    final index = frame.floor().clamp(0, chapters.length - 1);
    final next = math.min(index + 1, chapters.length - 1);
    final tint = Color.lerp(_accent(index), _accent(next), frame - index)!;
    return ClipRect(
        child: DecoratedBox(
      decoration: BoxDecoration(
          gradient: RadialGradient(radius: .85, colors: [
        Color.lerp(const Color(0xff091122), tint, .20)!,
        const Color(0xff091122),
      ])),
      child: Stack(alignment: Alignment.center, children: [
        Positioned.fill(child: CustomPaint(painter: _SignalPath(frame, tint))),
        for (final i in {index, next})
          Opacity(
              opacity: (1 - (frame - i).abs()).clamp(0, 1),
              child: Transform.translate(
                offset: Offset((i - frame) * 110, (i - frame) * 25),
                child: Transform.rotate(
                    angle: (i - frame) * .12,
                    child: FractionallySizedBox(
                      widthFactor: .68,
                      child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                            width: 264,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                                color: const Color(0xff15243c),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                    color: _accent(i).withValues(alpha: .65))),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(chapters[i].icon,
                                      color: _accent(i), size: 38),
                                  const SizedBox(height: 12),
                                  Text(chapters[i].screen,
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 8),
                                  _PreviewStrip(
                                      chapter: chapters[i], tint: _accent(i)),
                                  const SizedBox(height: 12),
                                  Row(children: [
                                    Icon(Icons.arrow_forward,
                                        size: 16, color: _accent(i)),
                                    const SizedBox(width: 6),
                                    Flexible(
                                        child: Text(chapters[i].action,
                                            style: TextStyle(
                                                color: _accent(i),
                                                fontSize: 15)))
                                  ]),
                                ]),
                          )),
                    )),
              )),
      ]),
    ));
  }
}

/// Illustrative controls mirror the task described in the caption.
class _PreviewStrip extends StatelessWidget {
  const _PreviewStrip({required this.chapter, required this.tint});
  final _Chapter chapter;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final (icon, labels) = switch (chapter.screen) {
      'Explore' => (Icons.search, ['Search by subject']),
      'Booking' => (Icons.schedule, ['10:00', '11:30']),
      'Sessions' => (Icons.event_available, ['Upcoming']),
      'Teaching' => (Icons.add, ['Add a lesson']),
      'Review Status' => (Icons.check_circle_outline, ['Approved']),
      _ => (Icons.swap_horiz, ['Learn', 'Teach']),
    };
    return Row(children: [
      for (final label in labels)
        Flexible(
            child: Container(
          margin: const EdgeInsets.only(right: 4),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
              color: tint.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 14, color: tint),
            const SizedBox(width: 4),
            Flexible(
                child: Text(label,
                    style: const TextStyle(fontSize: 13, color: Colors.white))),
          ]),
        )),
    ]);
  }
}

class _SignalPath extends CustomPainter {
  const _SignalPath(this.frame, this.tint);
  final double frame;
  final Color tint;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final radius = math.min(size.width * .47, size.height * .90);
    for (var i = 0; i < 3; i++) {
      canvas.save();
      canvas.rotate(-.28 + i * .22 + frame * .14);
      final ring = Rect.fromCenter(
          center: Offset.zero,
          width: radius * 2,
          height: radius * (.72 + i * .12));
      canvas.drawOval(
          ring,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = tint.withValues(alpha: .23));
      final angle = frame * 2.5 + i * 2;
      canvas.drawCircle(
          Offset(ring.width * .5 * math.cos(angle),
              ring.height * .5 * math.sin(angle)),
          3,
          Paint()..color = tint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SignalPath old) => old.frame != frame || old.tint != tint;
}
