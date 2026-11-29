import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../path/path_page.dart';
import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../data/booking_repository.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../../ui/confetti.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';

const _sprintSteps = {
  NextStep.join: 'Ingin bergabung',
  NextStep.anotherSession: 'Coba sesi lain dari mereka',
  NextStep.explore: 'Jelajah komunitas lain',
  NextStep.undecided: 'Belum tahu',
};
const _meetupSteps = {
  NextStep.comeAgain: 'Mau datang lagi',
  NextStep.undecided: 'Belum tahu',
};

typedef _ReflectionData = ({Booking booking, Reflection? saved});

/// Refleksi setelah hadir (M12).
class ReflectionPage extends StatelessWidget {
  const ReflectionPage({super.key, required this.sessionId});
  final int sessionId;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => Loader<_ReflectionData?>(() async {
      final repo = context.read<Repositories>().bookings;
      final mine = await repo.mine();
      final booking = mine.where((b) => b.session.id == sessionId).lastOrNull;
      if (booking == null) return null;
      final saved = booking.reflectionDone
          ? await repo.reflection(sessionId)
          : null;
      return (booking: booking, saved: saved);
    })..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Refleksi')),
      body: Consumer<Loader<_ReflectionData?>>(
        builder: (_, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          isEmpty: (_ReflectionData? b) => b == null,
          emptyText: 'Tiket tidak ditemukan',
          builder: (_ReflectionData? b) => _ReflectionForm(b!.booking, b.saved),
        ),
      ),
    ),
  );
}

class _ReflectionForm extends StatefulWidget {
  const _ReflectionForm(this.booking, this.saved);
  final Reflection? saved;
  final Booking booking;

  @override
  State<_ReflectionForm> createState() => _ReflectionFormState();
}

class _ReflectionFormState extends State<_ReflectionForm> {
  final _note = TextEditingController();
  int? _clarity;
  NextStep? _next;
  bool _busy = false;
  String? _error;
  bool _done = false;
  Uri? _joinUri;

  bool get _isSprint => widget.booking.activity.kind == ActivityKind.sprint;
  bool get _valid => _next != null && (!_isSprint || _clarity != null);

  @override
  void initState() {
    super.initState();
    _note.text = widget.saved?.note ?? '';
    _clarity = widget.saved?.fitClarity;
    _next = widget.saved?.nextStep;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final repos = context.read<Repositories>();
    setState(() {
      _busy = true;
      _error = null;
    });
    final now = context.read<Clock>()();
    try {
      await repos.bookings.reflect(
        widget.booking.session.id,
        fitClarity: _isSprint ? _clarity : null,
        note: _note.text.trim(),
        nextStep: _next!,
      );
      _done = true;
      if (mounted) showConfetti(context);
    } catch (e) {
      _error = errorMessage(e);
    }
    if (_done) refreshPathInBackground(repos);
    if (_done && _next == NextStep.join) {
      try {
        final o = await repos.catalog.organizer(
          widget.booking.activity.provider.id,
        );
        _joinUri = o.isOprecOpen(now) ? o.safeJoinUri : null;
      } catch (_) {
        // Refleksi sudah tersimpan; tautan oprec hanya pelengkap.
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _choices<T>(
    Map<T, String> options,
    T? selected,
    ValueChanged<T> onSelected,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final e in options.entries)
        ChoiceChip(
          label: Text(e.value),
          selected: e.key == selected,
          onSelected: (_) => setState(() => onSelected(e.key)),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PixelSprite(Sprites.triHappy, pixel: 6),
              const SizedBox(height: 12),
              const Text('Refleksi tersimpan'),
              if (widget.saved == null) ...[
                const SizedBox(height: 6),
                const Eyebrow('+10 XP untuk refleksimu'),
              ],
              const SizedBox(height: 16),
              if (_joinUri != null)
                FilledButton(
                  onPressed: () => context.read<OpenLink>()(_joinUri!),
                  child: const Text('Buka formulir resmi'),
                ),
              if (_next == NextStep.join)
                TextButton(
                  onPressed: () => context.push('/path'),
                  child: const Text('Lihat jalurmu'),
                ),
              TextButton(
                onPressed: () => context.go('/passport'),
                child: const Text('Ke Passport'),
              ),
            ],
          ),
        ),
      );
    }
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(widget.booking.activity.title, style: text.titleLarge),
        const SizedBox(height: 16),
        if (_isSprint) ...[
          const Text(
            'Seberapa jelas kecocokanmu dengan komunitas ini sekarang? (1 = belum jelas, 5 = sangat jelas)',
          ),
          const SizedBox(height: 8),
          _choices(
            {for (var i = 1; i <= 5; i++) i: '$i'},
            _clarity,
            (v) => _clarity = v,
          ),
          const SizedBox(height: 16),
        ],
        const Text('Langkah berikutnya'),
        const SizedBox(height: 8),
        _choices(
          _isSprint ? _sprintSteps : _meetupSteps,
          _next,
          (v) => _next = v,
        ),
        const SizedBox(height: 16),
        TextField(
          key: const Key('note'),
          controller: _note,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Catatan pribadi (opsional)',
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _valid && !_busy ? _submit : null,
          child: const Text('Kirim'),
        ),
      ],
    );
  }
}
