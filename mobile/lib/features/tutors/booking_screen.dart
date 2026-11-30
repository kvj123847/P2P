import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/app_state.dart';
import '../sessions/sessions_screen.dart';

class BookingScreen extends StatefulWidget {
  final Tutor tutor;
  const BookingScreen({super.key, required this.tutor});
  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  late Future<List<Session>> slots = fetch();
  Future<List<Session>> fetch() =>
      AppScope.read(context).availableSlots(widget.tutor.id);
  Session? selected;
  bool reviewing = false;
  bool saving = false;
  bool confirmed = false;
  String? error;

  Future<void> confirm() async {
    final slot = selected;
    if (slot == null || saving || confirmed) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await AppScope.read(context).bookSession(slot);
      if (mounted) setState(() => confirmed = true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.message;
        if ([404, 409, 400].contains(e.statusCode)) {
          reviewing = false;
          selected = null;
          slots = fetch();
        }
      });
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String when(Session slot) =>
      '${Fmt.dateTime(slot.dateTime)} ${slot.dateTime.timeZoneName}';
  String terms(Session slot) =>
      '${slot.durationMinutes} min · ${slot.type == SessionType.group ? "Group" : "One to one"} · ${Fmt.money(slot.price)}';

  @override
  Widget build(BuildContext context) {
    final slot = selected;
    return PopScope(
        canPop: !saving,
        child: Scaffold(
          appBar: AppBar(title: const Text('Book a session')),
          body: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: ListView(padding: const EdgeInsets.all(20), children: [
                    if (confirmed)
                      const Align(
                          alignment: Alignment.centerLeft,
                          child: Icon(Icons.check_circle,
                              size: 44, color: AppColors.success)),
                    Text(
                        confirmed
                            ? 'Booking confirmed'
                            : reviewing
                                ? 'Review your session'
                                : 'Choose a session',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    Text('With ${widget.tutor.name}'),
                    const SizedBox(height: 24),
                    if (error != null)
                      Semantics(
                          liveRegion: true,
                          child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Text(error!,
                                  style: const TextStyle(
                                      color: AppColors.error)))),
                    if (reviewing && slot != null) ...[
                      AppCard(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(slot.title,
                                style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 12),
                            Text(when(slot)),
                            const SizedBox(height: 8),
                            Text(terms(slot)),
                          ])),
                      const SizedBox(height: 24),
                      if (confirmed)
                        PrimaryButton(
                            label: 'View sessions',
                            onPressed: () => Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const SessionsScreen())))
                      else ...[
                        PrimaryButton(
                            label: 'Confirm booking',
                            loading: saving,
                            onPressed: confirm),
                        TextButton(
                            onPressed: saving
                                ? null
                                : () => setState(() {
                                      reviewing = false;
                                      error = null;
                                    }),
                            child: const Text('Change session')),
                      ],
                    ] else
                      FutureBuilder<List<Session>>(
                          future: slots,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState !=
                                ConnectionState.done) {
                              return const LinearProgressIndicator();
                            }
                            final available = snapshot.data ?? [];
                            if (snapshot.hasError || available.isEmpty) {
                              return AppCard(
                                  child: EmptyState(
                                      icon: Icons.event_busy,
                                      title: snapshot.hasError
                                          ? 'Availability unavailable'
                                          : 'No open sessions',
                                      message: snapshot.hasError
                                          ? 'Try loading the schedule again.'
                                          : 'Check back when the tutor lists another time.',
                                      actionLabel: 'Refresh availability',
                                      onAction: () => setState(() {
                                            slots = fetch();
                                          })));
                            }
                            return Column(children: [
                              for (final item in available)
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Card(
                                        child: RadioListTile<Session>(
                                            value: item,
                                            groupValue: selected,
                                            title: Text(item.title),
                                            subtitle: Text(
                                                '${when(item)}\n${terms(item)}'),
                                            onChanged: (value) => setState(
                                                () => selected = value)))),
                              const SizedBox(height: 12),
                              PrimaryButton(
                                  label: 'Review booking',
                                  onPressed: selected == null
                                      ? null
                                      : () => setState(() {
                                            reviewing = true;
                                            error = null;
                                          })),
                            ]);
                          }),
                  ]))),
        ));
  }
}
