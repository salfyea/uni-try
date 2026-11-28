import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import 'checkin_code.dart';
import '../../ui/confetti.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';

/// Scan QR check-in dari fasilitator (M11).
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  final _seen = <String>{};
  bool _busy = false;
  String? _message;
  int? _doneSession;

  Future<void> _onCode(String raw) async {
    // Kamera mengirim kode yang sama berkali-kali per detik.
    if (_busy || _doneSession != null || !_seen.add(raw)) return;
    final parsed = parseCheckinCode(raw);
    if (parsed == null) {
      setState(() => _message = 'QR ini bukan QR check-in UniTRY.');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await context.read<Repositories>().bookings.checkIn(
        parsed.sessionId,
        parsed.code,
      );
      _doneSession = parsed.sessionId;
      _message = 'Check-in berhasil';
      if (mounted) showConfetti(context);
    } catch (e) {
      _message = errorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan check-in')),
    body: Column(
      children: [
        Expanded(child: context.read<CodeScanner>()(_onCode)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (_busy) const CircularProgressIndicator(),
              if (_doneSession != null) ...[
                PixelSprite(Sprites.triHappy, pixel: 5),
                const SizedBox(height: 8),
              ],
              Text(
                _message ??
                    'Arahkan kamera ke QR yang ditunjukkan fasilitator.',
                textAlign: TextAlign.center,
              ),
              if (_doneSession != null)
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
