import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../path/path_page.dart';
import '../../app.dart';
import '../../core/api/api_exception.dart';
import 'checkin_code.dart';
import '../../ui/confetti.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';

/// Memindai QR check-in dari fasilitator (M11) atau QR booth Open House Unit.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _seen = <String>{};
  bool _busy = false;
  String? _message;
  bool _done = false;
  int? _boothId;

  Future<void> _onCode(String raw) async {
    // Kamera mengirim kode yang sama berkali-kali per detik.
    if (_busy || _done || !_seen.add(raw)) return;
    final session = parseCheckinCode(raw);
    final booth = session == null ? parseBoothCode(raw) : null;
    if (session == null && booth == null) {
      setState(() => _message = 'QR ini bukan QR UniTRY.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final repos = context.read<Repositories>();
    try {
      if (session != null) {
        await repos.bookings.checkIn(session.sessionId, session.code);
        _message = 'Check-in berhasil';
        refreshPathInBackground(repos);
      } else {
        final scan = await repos.openHouses.visit(booth!.boothId, booth.code);
        _message = 'Stempel booth ${scan.name} didapat';
        _boothId = scan.boothId;
      }
      _done = true;
      if (mounted) showConfetti(context);
    } catch (e) {
      _message = errorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pindai QR')),
    body: Column(
      children: [
        Expanded(child: context.read<CodeScanner>()(_onCode)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (_busy) const CircularProgressIndicator(),
              if (_done) ...[
                PixelSprite(Sprites.triHappy, pixel: 4),
                const SizedBox(height: 8),
              ],
              Text(
                _message ?? 'Arahkan kamera ke QR fasilitator atau booth unit.',
                textAlign: TextAlign.center,
              ),
              if (_done && _boothId != null)
                OutlinedButton(
                  key: const Key('scan-open-house'),
                  onPressed: () => context.pushReplacement('/open-house'),
                  child: const Text('Lihat booth lain'),
                ),
              if (_done)
                FilledButton(
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/home'),
                  child: const Text('Selesai'),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
