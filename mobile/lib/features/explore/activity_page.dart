import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/format/money.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/activity.dart';
import '../../models/enums.dart';
import '../../models/session.dart';
import '../booking/booking_controller.dart';
import 'labels.dart';

/// Detail kegiatan dan sesi-sesinya (M08).
class ActivityPage extends StatelessWidget {
  const ActivityPage({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context) {
    final catalog = context.read<Repositories>().catalog;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) {
            catalog.logView(id).ignore();
            return Loader(() => catalog.activity(id))..load();
          },
        ),
        ChangeNotifierProvider(
          create: (_) =>
              BookingController(context.read<Repositories>().bookings),
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Kegiatan'),
          actions: [
            IconButton(
              tooltip: 'Laporkan',
              icon: const Icon(Icons.flag_outlined),
              onPressed: () => _report(context),
            ),
          ],
        ),
        body: Consumer<Loader<Activity>>(
          builder: (_, loader, _) => AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (Activity a) => _ActivityBody(a),
          ),
        ),
      ),
    );
  }

  Future<void> _report(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final catalog = context.read<Repositories>().catalog;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    if (reason == null) return;
    try {
      await catalog.report(id, reason);
      messenger.showSnackBar(const SnackBar(content: Text('Laporan terkirim')));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

class _ActivityBody extends StatelessWidget {
  const _ActivityBody(this.a);
  final Activity a;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(a.title, style: text.headlineSmall),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => context.push('/providers/${a.provider.id}'),
            child: Text(a.provider.name),
          ),
        ),
        Text(a.description),
        const SizedBox(height: 12),
        _Info('Jenis', kindLabels[a.kind]!),
        _Info('Level', levelLabels[a.level]!),
        _Info('Durasi', '${a.durationMin} menit'),
        _Info('Biaya', formatCost(a.cost)),
        if (a.expectations.isNotEmpty)
          _Info('Yang akan kamu alami', a.expectations),
        if (a.requirements.isNotEmpty) _Info('Syarat', a.requirements),
        if (a.bringItems.isNotEmpty) _Info('Bawa', a.bringItems),
        if (a.dressCode.isNotEmpty) _Info('Pakaian', a.dressCode),
        const SizedBox(height: 16),
        Text('Jadwal', style: text.titleMedium),
        if (a.sessions.isEmpty) const Text('Belum ada jadwal.'),
        for (final s in a.sessions) _SessionTile(s, a.kind),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(label, style: Theme.of(context).textTheme.labelLarge),
        ),
        Expanded(child: Text(value)),
      ],
    ),
  );
}

class _SessionTile extends StatelessWidget {
  const _SessionTile(this.s, this.kind);
  final Session s;
  final ActivityKind kind;

  Future<void> _book(BuildContext context) async {
    final booking = context.read<BookingController>();
    final outcome = await booking.book(s.id);
    if (!context.mounted) return;
    switch (outcome) {
      case BookOutcome.ok:
        context.push('/tickets/${s.id}');
      case BookOutcome.failed:
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(booking.error!)));
        context.read<Loader<Activity>>().load();
      case BookOutcome.ignored:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<BookingController>().busy;
    final open = !s.isCancelled && context.read<Clock>()().isBefore(s.startsAt);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(formatWibRange(s.startsAt, s.endsAt)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${s.location} · ${campusLabels[s.campus]} · ${s.facilitator}'),
          Text(seatStatus(s)),
        ],
      ),
      isThreeLine: true,
      trailing: s.isCancelled
          ? null
          : FilledButton(
              onPressed: open && !s.isFull && !busy
                  ? () => _book(context)
                  : null,
              child: Text(kind == ActivityKind.meetup ? 'Aku ikut' : 'Daftar'),
            ),
    );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Laporkan kegiatan'),
    content: TextField(
      key: const Key('report-reason'),
      controller: _reason,
      maxLines: 3,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(hintText: 'Apa yang bermasalah?'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        onPressed: _reason.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _reason.text.trim()),
        child: const Text('Kirim'),
      ),
    ],
  );
}
