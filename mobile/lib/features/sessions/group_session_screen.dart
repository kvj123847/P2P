import 'package:flutter/widgets.dart';
import '../../models/models.dart';
import 'live_video_screen.dart';

class GroupSessionScreen extends StatelessWidget {
  const GroupSessionScreen({super.key, required this.session});
  final Session session;

  @override
  Widget build(BuildContext context) => LiveVideoScreen(session: session);
}
