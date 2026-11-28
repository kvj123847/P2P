import 'package:flutter/material.dart';

import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../services/api_service.dart';

class BookingScreen extends StatefulWidget {
  final Tutor tutor;

  const BookingScreen({super.key, required this.tutor});

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late Future<List<Session>> slots = AppScope.read(context).availableSlots(widget.tutor.id);
  Session? selected;
  bool saving = false;

  Future<void> confirm() async {
    final slot = selected;
    if (slot == null || saving) return;
    setState(() => saving = true);
    try {
      await AppScope.read(context).bookSession(slot);
      if (!mounted) return;
      showSnack(context, 'Booking confirmed. Find it in Sessions.');
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (!mounted) return;
      showSnack(context, error.message);
      reload();
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  void reload() => setState(() {
    selected = null;
    slots = AppScope.read(context).availableSlots(widget.tutor.id);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Book a session')),
      body: Align(alignment: Alignment.topCenter, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: FutureBuilder<List<Session>>(future: slots, builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final available = snapshot.data ?? [];
          return ListView(padding: const EdgeInsets.all(24), children: [
            Text(widget.tutor.name, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            if (snapshot.hasError || available.isEmpty) ...[
              Text(snapshot.hasError ? 'Could not load availability.' : 'No free sessions are currently listed.'),
              TextButton(onPressed: reload, child: const Text('Refresh availability')),
            ],
            for (final slot in available)
              RadioListTile<Session>(value: slot, groupValue: selected,
                onChanged: saving ? null : (value) => setState(() => selected = value),
                title: Text(slot.title), subtitle: Text('${Fmt.dateTime(slot.dateTime)} ${slot.dateTime.timeZoneName}\n${slot.durationMinutes} min ? ${slot.type == SessionType.group ? "Group" : "One to one"} ? Free')),
            if (available.isNotEmpty) PrimaryButton(label: 'Confirm booking',
              loading: saving, onPressed: selected == null ? null : confirm),
          ]);
        }),
      )),
    );
  }
}
