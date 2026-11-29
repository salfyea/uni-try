import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/format/wib.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/open_house.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../explore/labels.dart';
import '../../models/enums.dart';

/// Open House Unit: daftar acara, lalu booth-booth unit yang bisa dipindai untuk dapat stempel.
class OpenHousePage extends StatelessWidget {
  const OpenHousePage({super.key});

  @override
  Widget build(BuildContext context) {
    final repos = context.read<Repositories>();
    return ChangeNotifierProvider(
      create: (_) => Loader<List<OpenHouse>>(() async {
        final houses = await repos.openHouses.list();
        // Acara yang sedang berlangsung ditampilkan lengkap dengan booth-nya.
        return [for (final h in houses) await repos.openHouses.detail(h.id)];
      })..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Open House Unit')),
        body: Consumer<Loader<List<OpenHouse>>>(
          builder: (context, loader, _) => AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (List<OpenHouse> houses) =>
                _Body(houses: houses, reload: loader.load),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({required this.houses, required this.reload});
  final List<OpenHouse> houses;
  final Future<void> Function() reload;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  final _busy = <int>{};

  Future<void> _toggleInterest(Booth booth) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!_busy.add(booth.id)) return;
    try {
      await context.read<Repositories>().openHouses.setInterest(
        booth.id,
        !booth.interested,
      );
      await widget.reload();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      _busy.remove(booth.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = context.read<Clock>()();
    final h = context.hue;
    if (widget.houses.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SoftCard(
            child: Column(
              children: [
                PixelSprite(Sprites.triIdle, pixel: 3),
                const SizedBox(height: 10),
                Text(
                  'Belum ada Open House Unit yang dijadwalkan. Kabar berikutnya muncul di sini.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        for (final house in widget.houses) ...[
          SectionHeader(
            eyebrow: house.runningAt(now)
                ? 'Sedang berlangsung'
                : 'Akan datang',
            title: house.title,
          ),
          const SizedBox(height: 4),
          Text(
            '${formatWibRange(house.startsAt, house.endsAt)} · ${house.location} · ${campusLabels[fromWire(Campus.values, house.campus)]}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SoftCard(
            child: Row(
              children: [
                PixelSprite(Sprites.flag, pixel: 3),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${house.visited} dari ${house.booths} booth dikunjungi',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (house.runningAt(now))
            FilledButton(
              key: const Key('open-house-scan'),
              onPressed: () => context.push('/scan'),
              child: const Text('Pindai QR booth'),
            )
          else
            Text(
              'Pemindaian dibuka saat acara dimulai.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 16),
          for (final booth in house.boothList) ...[
            SoftCard(
              borderColor: booth.visited ? h.mint : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          booth.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (booth.visited)
                        const StatusPill(label: 'Sudah dikunjungi'),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      organizerTypeLabels[booth.type],
                      if (booth.category.isNotEmpty) booth.category,
                    ].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (booth.visited) ...[
                    const SizedBox(height: 10),
                    OutlinedButton(
                      key: Key('booth-interest-${booth.id}'),
                      onPressed: () => _toggleInterest(booth),
                      child: Text(
                        booth.interested
                            ? 'Tertarik: emailku dibagikan (batalkan)'
                            : 'Tertarik, boleh kabari aku',
                      ),
                    ),
                    if (!booth.interested)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'Emailmu baru terlihat oleh unit ini kalau kamu menekan tombol ini.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}
