import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../trial/trial_shortcut.dart';
import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/format/money.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/activity.dart';
import '../../models/enums.dart';
import '../../models/session.dart';
import '../../ui/avatar.dart';
import '../../ui/cards.dart';
import '../../ui/confetti.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';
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
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }
}

class _ActivityBody extends StatelessWidget {
  const _ActivityBody(this.a);
  final Activity a;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final h = context.hue;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Eyebrow(kindLabels[a.kind]!),
        const SizedBox(height: 6),
        Semantics(
          header: true,
          child: Text(a.title, style: text.headlineSmall),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              alignment: Alignment.centerLeft,
            ),
            onPressed: () => context.push('/providers/${a.provider.id}'),
            child: Text(a.provider.name),
          ),
        ),
        Text(a.description, style: text.bodyLarge),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            InfoChip(levelLabels[a.level]!),
            InfoChip(
              '${a.durationMin} menit',
              color: h.sky.withValues(alpha: 0.28),
            ),
            InfoChip(
              formatCost(a.cost),
              color: h.butter.withValues(alpha: 0.35),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (a.expectations.isNotEmpty)
          _Info('Yang akan kamu alami', a.expectations),
        if (a.requirements.isNotEmpty) _Info('Syarat', a.requirements),
        if (a.bringItems.isNotEmpty) _Info('Bawa', a.bringItems),
        if (a.dressCode.isNotEmpty) _Info('Pakaian', a.dressCode),
        const SizedBox(height: 12),
        TrialShortcut(tags: a.tags),
        const SectionHeader(eyebrow: 'Pilih waktumu', title: 'Jadwal'),
        const SizedBox(height: 12),
        if (a.sessions.isEmpty) const Text('Belum ada jadwal.'),
        for (final s in a.sessions) ...[
          _SessionTile(s, a.kind),
          const SizedBox(height: 10),
        ],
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
    padding: const EdgeInsets.only(bottom: 12),
    child: SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(label),
          const SizedBox(height: 6),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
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
        showConfetti(context);
        context.push('/tickets/${s.id}');
      case BookOutcome.failed:
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(booking.error!)));
        context.read<Loader<Activity>>().load();
      case BookOutcome.ignored:
        break;
    }
  }

  Future<void> _setWaiting(
    BuildContext context, {
    required bool waiting,
  }) async {
    final booking = context.read<BookingController>();
    final loader = context.read<Loader<Activity>>();
    final messenger = ScaffoldMessenger.of(context);
    final outcome = await booking.setWaiting(s.id, waiting: waiting);
    if (outcome == WaitlistOutcome.ignored) return;
    if (outcome == WaitlistOutcome.failed) {
      messenger.showSnackBar(SnackBar(content: Text(booking.error!)));
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            waiting
                ? 'Kamu masuk daftar tunggu. Kami beri tahu kalau ada kursi kosong.'
                : 'Kamu keluar dari daftar tunggu.',
          ),
        ),
      );
    }
    // Muat ulang supaya posisi dan sisa kursi terbaru terlihat.
    await loader.load();
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<BookingController>().busy;
    final open = !s.isCancelled && context.read<Clock>()().isBefore(s.startsAt);
    // Jumlah yang ikut hanya diketahui bila kuota terbatas; gambarnya sekadar penanda jumlah.
    final joined = (s.capacity != null && s.remaining != null)
        ? s.capacity! - s.remaining!
        : 0;
    final shown = joined.clamp(0, 4);
    // Antre hanya untuk sesi berkuota yang penuh dan belum mulai.
    final canQueue = open && s.isFull && !s.isUnlimited && !s.isWaiting;
    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatWibRange(s.startsAt, s.endsAt),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.location} · ${campusLabels[s.campus]} · ${s.facilitator}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!s.isCancelled) ...[
                const SizedBox(width: 12),
                if (s.isWaiting)
                  OutlinedButton(
                    key: Key('waitlist-leave-${s.id}'),
                    onPressed: busy
                        ? null
                        : () => _setWaiting(context, waiting: false),
                    child: const Text('Keluar antrean'),
                  )
                else if (canQueue)
                  FilledButton.tonal(
                    key: Key('waitlist-join-${s.id}'),
                    onPressed: busy
                        ? null
                        : () => _setWaiting(context, waiting: true),
                    child: const Text('Antre'),
                  )
                else
                  FilledButton(
                    onPressed: open && !s.isFull && !busy
                        ? () => _book(context)
                        : null,
                    child: Text(
                      kind == ActivityKind.meetup ? 'Aku ikut' : 'Daftar',
                    ),
                  ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (shown > 0) ...[
                AvatarStack(
                  people: [
                    for (var i = 0; i < shown; i++)
                      AvatarSpec.fromSeed(s.id * 13 + i),
                  ],
                  extra: joined - shown,
                  pixel: 3,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  seatStatus(s),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          if (s.isWaiting || (s.isFull && s.waitlistCount > 0)) ...[
            const SizedBox(height: 6),
            Text(
              s.isWaiting
                  ? 'Kamu antre ke-${s.waitlistPosition}. Kalau ada yang batal, kamu otomatis terdaftar.'
                  : '${s.waitlistCount} orang mengantre',
              key: Key('waitlist-status-${s.id}'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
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
