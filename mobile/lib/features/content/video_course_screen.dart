import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../../core/widgets/common_widgets.dart';
import 'course_details_screen.dart';

class VideoCourseScreen extends StatefulWidget {
  final Course course;
  final int startLesson;
  const VideoCourseScreen({super.key, required this.course, this.startLesson = 0});
  @override
  State<VideoCourseScreen> createState() => _VideoCourseState();
}

class _VideoCourseState extends State<VideoCourseScreen> {
  VideoPlayerController? controller;
  String? error;
  late final index = widget.startLesson.clamp(0, widget.course.lessons.isEmpty ? 0 : widget.course.lessons.length - 1);
  Lesson? get lesson => widget.course.lessons.elementAtOrNull(index);

  @override
  void initState() { super.initState(); load(); }

  Future<void> load() async {
    final uri = Uri.tryParse(lesson?.videoUrl ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      setState(() => error = 'This lesson has no available video.');
      return;
    }
    final next = VideoPlayerController.networkUrl(uri);
    final old = controller;
    setState(() { controller = next; error = null; });
    await old?.dispose();
    try {
      await next.initialize();
      if (mounted && identical(controller, next)) setState(() {});
    } catch (_) {
      if (mounted && identical(controller, next)) setState(() => error = 'Unable to load this video.');
    }
  }

  @override
  void dispose() { controller?.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final player = controller;
    return Scaffold(appBar: AppBar(title: Text(lesson?.title ?? widget.course.title)),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (error != null) ...[Text(error!), TextButton(onPressed: load, child: const Text('Try again'))]
        else if (player == null || !player.value.isInitialized) const Center(child: CircularProgressIndicator())
        else ValueListenableBuilder<VideoPlayerValue>(valueListenable: player, builder: (_, value, __) {
          if (value.hasError) return TextButton(onPressed: load, child: const Text('Playback failed. Try again'));
          return Column(children: [
            AspectRatio(aspectRatio: value.aspectRatio, child: Stack(alignment: Alignment.center, children: [
              VideoPlayer(player), if (value.isBuffering) const CircularProgressIndicator(),
            ])),
            VideoProgressIndicator(player, allowScrubbing: true),
            Wrap(children: [
              IconButton(tooltip: value.isPlaying ? 'Pause' : 'Play', icon: Icon(value.isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: value.isPlaying ? player.pause : player.play),
              DropdownButton<double>(value: value.playbackSpeed, items: [0.75,1.0,1.25,1.5,2.0].map((s) =>
                DropdownMenuItem(value: s, child: Text('${s}x'))).toList(), onChanged: (s) { if (s != null) player.setPlaybackSpeed(s); }),
              IconButton(tooltip: 'Fullscreen', icon: const Icon(Icons.fullscreen), onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => Scaffold(backgroundColor: Colors.black, appBar: AppBar(),
                  body: Center(child: AspectRatio(aspectRatio: value.aspectRatio, child: VideoPlayer(player))))))),
            ]),
          ]);
        }),
        if (lesson?.body.isNotEmpty == true) Text(lesson!.body),
        if (player?.value.isInitialized == true && AppScope.of(context).isEnrolled(widget.course))
          TextButton(onPressed: () async {
            try {
              await AppScope.read(context).markLessonDone(widget.course, index);
              if (!context.mounted) return;
              if (index + 1 < widget.course.lessons.length) {
                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) =>
                  CourseDetailsScreen.playerFor(widget.course, lesson: index + 1)));
              } else { Navigator.pop(context); }
            } on ApiException catch (e) { if (context.mounted) showSnack(context,e.message); }
          }, child: const Text('Complete lesson')),
      ]));
  }
}
