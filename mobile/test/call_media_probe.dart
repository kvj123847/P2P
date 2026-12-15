import 'package:flutter/material.dart';
import 'package:peer_learning_mobile/features/sessions/live_video_screen.dart';
import 'package:peer_learning_mobile/models/models.dart';

// Browser rehearsal entry point. The production call screen contacts the real
// local session engine; the browser runner supplies each participant's identity.
void main() {
  final params = Uri.base.queryParameters;
  final group = params['type'] == 'group';
  runApp(MaterialApp(
      home: LiveVideoScreen(
          session: Session(
    id: params['room']!,
    title: 'Video rehearsal',
    tutorName: 'Mentor',
    subject: 'Mathematics',
    type: group ? SessionType.group : SessionType.oneToOne,
    dateTime: DateTime.now(),
    durationMinutes: 30,
    participants: group ? 3 : 2,
    status: SessionStatus.upcoming,
    price: 0,
  ))));
}
