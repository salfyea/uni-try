import 'package:flutter/material.dart';

import '../../ui/cards.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../explore/labels.dart';

/// Tiket satu sesi (M09): status, batal, check-in, atau refleksi.
class TicketPage extends StatelessWidget {
  const TicketPage({super.key, required this.sessionId});
  final int sessionId;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => Loader<Booking?>(() async {
      final mine = await context.read<Repositories>().bookings.mine();
      return mine.where((b) => b.session.id == sessionId).lastOrNull;
    })..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Tiket')),
      body: Consumer<Loader<Booking?>>(
        builder: (_, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          isEmpty: (Booking? b) => b == null,
          emptyText: 'Tiket tidak ditemukan',
          builder: (Booking? b) => _TicketBody(b!),
        ),
      ),
    ),
  );
}

class _TicketBody extends StatelessWidget {
  const _TicketBody(this.b);
  final Booking b;

  String _status(DateTime now) {
    if (b.session.isCancelled) {
      return 'Dibatalkan (${b.session.cancelReason ?? '-'})';
    }
    if (b.status == BookingStatus.cancelled) {
      return 'Kamu membatalkan booking ini';
    }
    if (b.attendedAt != null) return 'Hadir · ${formatWib(b.attendedAt!)}';
    return b.isNoShow(now) ? 'Tidak hadir' : 'Terdaftar';
  }

  Future<void> _cancel(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Batalkan booking?'),
        content: const Text('Kursimu akan diberikan ke orang lain.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Ya, batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<Repositories>().bookings.cancel(b.session.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('Booking dibatalkan')),
      );
      if (context.mounted) context.go('/schedule');
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = context.read<Clock>()();
    final s = b.session;
    final active = b.status == BookingStatus.booked && !s.isCancelled;
    final canCancel = active && now.isBefore(s.startsAt);
    final canScan = active && b.attendedAt == null && s.isCheckinOpen(now);
    final canReflect = b.attendedAt != null && !now.isBefore(s.endsAt);
    final canBuddy = active && b.attendedAt == null && now.isBefore(s.endsAt);
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SoftCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Eyebrow('Tiket'),
                          const SizedBox(height: 6),
                          Semantics(
                            header: true,
                            child: Text(
                              b.activity.title,
                              style: text.headlineSmall,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            b.activity.provider.name,
                            style: text.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    PixelSprite(Sprites.ticket, pixel: 4),
                  ],
                ),
              ),
              const _Perforation(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatWibRange(s.startsAt, s.endsAt),
                      style: text.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${s.location} · ${campusLabels[s.campus]}',
                      style: text.bodyMedium,
                    ),
                    Text(
                      'Difasilitasi ${s.facilitator}',
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    InfoChip(
                      _status(now),
                      color:
                          s.isCancelled || b.status == BookingStatus.cancelled
                          ? context.hue.coral.withValues(alpha: 0.3)
                          : b.attendedAt != null
                          ? context.hue.mint.withValues(alpha: 0.4)
                          : context.hue.butter.withValues(alpha: 0.4),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (canScan)
          FilledButton(
            onPressed: () async {
              final loader = context.read<Loader<Booking?>>();
              await context.push('/scan');
              loader.load();
            },
            child: const Text('Scan check-in'),
          ),
        if (canBuddy)
          OutlinedButton(
            key: const Key('open-buddy'),
            onPressed: () => context.push('/buddy/${s.id}'),
            child: const Text('Cari teman datang'),
          ),
        if (canReflect)
          FilledButton(
            onPressed: () async {
              final loader = context.read<Loader<Booking?>>();
              await context.push('/reflect/${s.id}');
              if (context.mounted) loader.load();
            },
            child: Text(b.reflectionDone ? 'Revisi refleksi' : 'Isi refleksi'),
          ),
        if (canCancel)
          OutlinedButton(
            onPressed: () => _cancel(context),
            child: const Text('Batalkan'),
          ),
      ],
    );
  }
}

/// Garis putus-putus dengan takik di kiri-kanan, seperti sobekan tiket.
class _Perforation extends StatelessWidget {
  const _Perforation();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return SizedBox(
      height: 14,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Row(
            children: [
              for (var i = 0; i < 28; i++)
                Expanded(
                  child: i.isEven
                      ? Container(height: 2, color: h.line)
                      : const SizedBox(),
                ),
            ],
          ),
          Positioned(left: -8, child: _Notch(h.paper, h.line)),
          Positioned(right: -8, child: _Notch(h.paper, h.line)),
        ],
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch(this.fill, this.line);
  final Color fill, line;

  @override
  Widget build(BuildContext context) => Container(
    width: 16,
    height: 16,
    decoration: BoxDecoration(
      color: fill,
      shape: BoxShape.circle,
      border: Border.all(color: line, width: 1.5),
    ),
  );
}
