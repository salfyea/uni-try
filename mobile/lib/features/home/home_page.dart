import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../core/state/async_state.dart';
import '../../core/state/loader.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../../models/recommendation.dart';
import '../matchmaker/profile_controller.dart';
import '../notifications/notification_controller.dart';

/// Beranda (M05, baseline). Peta dungeon menyusul; untuk sekarang placeholder.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    // Profil yang gagal dimuat saat server baru bangun dicoba lagi saat Beranda dibuka.
    final profile = context.read<ProfileController>();
    if (profile.state is AsyncFailure) profile.load();
  }

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => Loader(repos.bookings.mine)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => Loader(repos.recommendations.fetch)..load(),
        ),
        ChangeNotifierProvider(
          create: (_) => NotificationController(repos.passport)..load(),
        ),
      ],
      child: Scaffold(
        appBar: AppBar(
          title: const Text('UniTRY'),
          actions: [
            IconButton(
              tooltip: 'Scan check-in',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => context.push('/scan'),
            ),
            const _NotificationButton(),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: const [
            _MapPlaceholder(),
            SizedBox(height: 24),
            _Today(),
            SizedBox(height: 24),
            _TopRecommendations(),
          ],
        ),
      ),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton();

  @override
  Widget build(BuildContext context) {
    final c = context.watch<NotificationController>();
    return IconButton(
      tooltip: 'Notifikasi',
      icon: Badge(
        isLabelVisible: c.unreadCount > 0,
        label: Text('${c.unreadCount}'),
        child: const Icon(Icons.notifications_outlined),
      ),
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        builder: (sheetContext) => SafeArea(
          child: c.items.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Belum ada notifikasi.'),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final n in c.items)
                      ListTile(
                        title: Text(n.message),
                        subtitle: Text(formatWib(n.createdAt)),
                        onTap: () async {
                          Navigator.of(sheetContext).pop();
                          if (!n.read) {
                            try {
                              await c.markRead(n.id);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Gagal menandai notifikasi sudah dibaca.',
                                    ),
                                  ),
                                );
                              }
                            }
                          }
                          if (context.mounted) {
                            context.push('/tickets/${n.sessionId}');
                          }
                        },
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _MapPlaceholder extends StatelessWidget {
  const _MapPlaceholder();

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Peta kampus', style: Theme.of(context).textTheme.titleMedium),
          const Text('Peta interaktif sedang disiapkan.'),
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: () => context.go('/explore'),
            child: const Text('Lihat daftar kegiatan'),
          ),
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.action});
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?action,
        ],
      ),
      child,
    ],
  );
}

/// Bagian kecil di Beranda: gagal memuat cukup ditampilkan sebaris dengan tombol ulang.
Widget _compact<T>(
  AsyncState<T> state,
  VoidCallback retry,
  Widget Function(T) builder,
) => switch (state) {
  AsyncLoading() => const Padding(
    padding: EdgeInsets.all(8),
    child: LinearProgressIndicator(),
  ),
  AsyncFailure(:final message) => Row(
    children: [
      Expanded(child: Text(message)),
      TextButton(onPressed: retry, child: const Text('Coba lagi')),
    ],
  ),
  AsyncData(:final value) => builder(value),
};

class _Today extends StatelessWidget {
  const _Today();

  @override
  Widget build(BuildContext context) {
    final loader = context.watch<Loader<List<Booking>>>();
    final now = context.read<Clock>()();
    return _Section(
      title: 'Hari ini',
      child: _compact(loader.state, loader.load, (List<Booking> all) {
        final today =
            all
                .where(
                  (b) =>
                      b.status == BookingStatus.booked &&
                      b.session.endsAt.isAfter(now) &&
                      isSameWibDay(b.session.startsAt, now),
                )
                .toList()
              ..sort(
                (a, b) => a.session.startsAt.compareTo(b.session.startsAt),
              );
        if (today.isEmpty) return const Text('Tidak ada kegiatan hari ini.');
        return Column(
          children: [
            for (final b in today)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(b.activity.title),
                subtitle: Text(
                  b.session.isCancelled
                      ? 'Dibatalkan: ${b.session.cancelReason ?? '-'}'
                      : formatWibRange(b.session.startsAt, b.session.endsAt),
                ),
                onTap: () => context.push('/tickets/${b.session.id}'),
              ),
          ],
        );
      }),
    );
  }
}

class _TopRecommendations extends StatelessWidget {
  const _TopRecommendations();

  @override
  Widget build(BuildContext context) {
    final loader = context.watch<Loader<List<Recommendation>>>();
    return _Section(
      title: 'Rekomendasi untukmu',
      action: TextButton(
        onPressed: () => context.push('/recommendations'),
        child: const Text('Lihat semua'),
      ),
      child: _compact(loader.state, loader.load, (List<Recommendation> recs) {
        if (recs.isEmpty) return const Text('Belum ada rekomendasi.');
        return Column(
          children: [
            for (final r in recs.take(3))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(r.activity.title),
                subtitle: Text(
                  formatWibRange(r.session.startsAt, r.session.endsAt),
                ),
                onTap: () => context.push('/activities/${r.activity.id}'),
              ),
          ],
        );
      }),
    );
  }
}
