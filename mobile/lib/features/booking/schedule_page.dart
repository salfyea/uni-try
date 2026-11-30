import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../../models/waitlist_entry.dart';
import '../../ui/cards.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';

/// Jadwal saya (M10): akan datang dan riwayat.
class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider(
        create: (_) =>
            Loader(context.read<Repositories>().bookings.mine)..load(),
      ),
      // Antrean hanya pelengkap: bila gagal dimuat, jadwal tetap tampil tanpanya.
      ChangeNotifierProvider(
        create: (_) =>
            Loader(context.read<Repositories>().bookings.myWaitlist)..load(),
      ),
    ],
    child: DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Jadwal saya'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Akan datang'),
              Tab(text: 'Riwayat'),
            ],
          ),
        ),
        body: Consumer<Loader<List<Booking>>>(
          builder: (context, loader, _) {
            final now = context.read<Clock>()();
            final waiting = switch (context
                .watch<Loader<List<WaitlistEntry>>>()
                .state) {
              AsyncData(:final value) => value,
              _ => const <WaitlistEntry>[],
            };
            bool upcoming(Booking b) =>
                b.status == BookingStatus.booked &&
                b.session.endsAt.isAfter(now);
            return AsyncView(
              state: loader.state,
              onRetry: loader.load,
              builder: (List<Booking> all) => TabBarView(
                children: [
                  _BookingList(
                    all.where(upcoming).toList()..sort(
                      (a, b) =>
                          a.session.startsAt.compareTo(b.session.startsAt),
                    ),
                    waiting: waiting,
                    empty: 'Belum ada jadwal. Yuk cari kegiatan!',
                    emptyAction: FilledButton(
                      onPressed: () => context.go('/explore'),
                      child: const Text('Jelajah'),
                    ),
                  ),
                  _BookingList(
                    all.where((b) => !upcoming(b)).toList()..sort(
                      (a, b) =>
                          b.session.startsAt.compareTo(a.session.startsAt),
                    ),
                    empty: 'Belum ada riwayat.',
                  ),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _BookingList extends StatelessWidget {
  const _BookingList(
    this.items, {
    required this.empty,
    this.emptyAction,
    this.waiting = const [],
  });
  final List<Booking> items;
  final List<WaitlistEntry> waiting;
  final String empty;
  final Widget? emptyAction;

  String _note(Booking b, DateTime now) {
    if (b.session.isCancelled) {
      return 'Dibatalkan (${b.session.cancelReason ?? '-'})';
    }
    if (b.status == BookingStatus.cancelled) return 'Kamu membatalkan';
    if (b.attendedAt != null) return 'Hadir';
    return b.isNoShow(now) ? 'Tidak hadir' : 'Terdaftar';
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty && waiting.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelSprite(Sprites.triIdle, pixel: 3),
            const SizedBox(height: 12),
            Text(empty, style: Theme.of(context).textTheme.bodyLarge),
            if (emptyAction != null) ...[
              const SizedBox(height: 16),
              emptyAction!,
            ],
          ],
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: waiting.length + items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) {
        if (i < waiting.length) {
          final w = waiting[i];
          return ListingCard(
            eyebrow: 'Daftar tunggu · antre ke-${w.position}',
            title: w.activity.title,
            lines: [
              formatWibRange(w.session.startsAt, w.session.endsAt),
              'Kamu otomatis terdaftar kalau ada yang batal.',
            ],
            leading: PixelSprite(Sprites.sparkle, pixel: 3),
            onTap: () => context.push('/activities/${w.activity.id}'),
          );
        }
        final b = items[i - waiting.length];
        return ListingCard(
          eyebrow: _note(b, context.read<Clock>()()),
          title: b.activity.title,
          lines: [formatWibRange(b.session.startsAt, b.session.endsAt)],
          leading: PixelSprite(
            b.attendedAt != null ? Sprites.check : Sprites.ticket,
            pixel: 3,
          ),
          onTap: () => context.push('/tickets/${b.session.id}'),
        );
      },
    );
  }
}
