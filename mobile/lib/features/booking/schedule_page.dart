import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';

/// Jadwal saya (M10): akan datang dan riwayat.
class SchedulePage extends StatelessWidget {
  const SchedulePage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => Loader(context.read<Repositories>().bookings.mine)..load(),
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
  const _BookingList(this.items, {required this.empty, this.emptyAction});
  final List<Booking> items;
  final String empty;
  final Widget? emptyAction;

  String _note(Booking b, DateTime now) {
    if (b.session.isCancelled) {
      return 'Dibatalkan: ${b.session.cancelReason ?? '-'}';
    }
    if (b.status == BookingStatus.cancelled) return 'Kamu membatalkan';
    if (b.attendedAt != null) return 'Hadir';
    return b.isNoShow(now) ? 'Tidak hadir' : 'Terdaftar';
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(empty),
            if (emptyAction != null) ...[
              const SizedBox(height: 16),
              emptyAction!,
            ],
          ],
        ),
      );
    }
    return ListView.builder(
      itemCount: items.length,
      itemBuilder: (_, i) {
        final b = items[i];
        return ListTile(
          title: Text(b.activity.title),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(formatWibRange(b.session.startsAt, b.session.endsAt)),
              Text(_note(b, context.read<Clock>()())),
            ],
          ),
          isThreeLine: true,
          onTap: () => context.push('/tickets/${b.session.id}'),
        );
      },
    );
  }
}
