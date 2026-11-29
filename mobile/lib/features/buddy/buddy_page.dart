import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../data/buddy_repository.dart';
import '../../models/buddy.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';

/// Teman kegiatan: cari teman untuk datang ke satu sesi. Sepenuhnya pilihan sendiri:
/// kartu orang lain baru terlihat setelah kamu membuat kartumu, tidak ada pesan bebas, dan
/// kontak baru terbuka kalau kedua pihak sudah saling setuju.
class BuddyPage extends StatelessWidget {
  const BuddyPage({super.key, required this.sessionId});
  final int sessionId;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<Repositories>().buddies;
    return ChangeNotifierProvider(
      create: (_) => Loader<BuddyBoard>(() => repo.board(sessionId))..load(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Teman kegiatan')),
        body: Consumer<Loader<BuddyBoard>>(
          builder: (context, loader, _) => AsyncView(
            state: loader.state,
            onRetry: loader.load,
            builder: (BuddyBoard board) =>
                _Body(sessionId: sessionId, board: board, reload: loader.load),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatefulWidget {
  const _Body({
    required this.sessionId,
    required this.board,
    required this.reload,
  });
  final int sessionId;
  final BuddyBoard board;
  final Future<void> Function() reload;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  late final _alias = TextEditingController(text: widget.board.mine?.alias);
  late final _note = TextEditingController(text: widget.board.mine?.note);
  late final _contact = TextEditingController(text: widget.board.mine?.contact);
  late bool _editing = widget.board.mine == null;
  bool _busy = false;

  @override
  void dispose() {
    _alias.dispose();
    _note.dispose();
    _contact.dispose();
    super.dispose();
  }

  BuddyRepository get _repo => context.read<Repositories>().buddies;

  /// Menjalankan satu aksi dan memuat ulang; kegagalan ditampilkan apa adanya dari server.
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await action();
      await widget.reload();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_alias.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Isi nama panggilan dulu.')));
      return;
    }
    await _run(() async {
      await _repo.save(
        widget.sessionId,
        alias: _alias.text,
        note: _note.text,
        contact: _contact.text,
      );
      _editing = false;
    });
  }

  Future<bool> _confirm(String title, String message, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;

  Widget _form() => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('buddy-alias'),
          controller: _alias,
          maxLength: 24,
          decoration: const InputDecoration(
            labelText: 'Nama panggilan',
            helperText: 'Bukan nama aslimu.',
          ),
        ),
        TextField(
          key: const Key('buddy-note'),
          controller: _note,
          maxLength: 80,
          decoration: const InputDecoration(
            labelText: 'Catatan singkat (opsional)',
            helperText: 'Misalnya: baru semester 3, suka robot.',
          ),
        ),
        TextField(
          key: const Key('buddy-contact'),
          controller: _contact,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Kontak (opsional)',
            helperText: 'Akun Instagram atau Line. Baru dilihat orang yang kamu setujui.',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Jangan menulis tautan, email, atau nomor telepon di nama dan catatan. '
          'Emailmu tidak pernah dibagikan.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton(
              key: const Key('buddy-save'),
              onPressed: _busy ? null : _save,
              child: Text(
                widget.board.mine == null ? 'Aktifkan kartuku' : 'Simpan',
              ),
            ),
            if (widget.board.mine != null) ...[
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => setState(() => _editing = false),
                child: const Text('Batal'),
              ),
            ],
          ],
        ),
      ],
    ),
  );

  Widget _mine(BuddyCard card) => SoftCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Kartumu'),
        const SizedBox(height: 6),
        Text(card.alias, style: Theme.of(context).textTheme.titleMedium),
        if (card.note.isNotEmpty) Text(card.note),
        Text(
          card.contact.isEmpty
              ? 'Tanpa kontak: ketemuan langsung di lokasi.'
              : 'Kontakmu hanya terlihat oleh orang yang kamu setujui.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton(
              key: const Key('buddy-edit'),
              onPressed: () => setState(() => _editing = true),
              child: const Text('Ubah'),
            ),
            OutlinedButton(
              key: const Key('buddy-withdraw'),
              onPressed: _busy
                  ? null
                  : () async {
                      if (await _confirm(
                        'Tarik kartu?',
                        'Kartu, ajakan, dan pasanganmu di sesi ini akan hilang.',
                        'Tarik',
                      )) {
                        await _run(() => _repo.withdraw(widget.sessionId));
                        _alias.clear();
                        _note.clear();
                        _contact.clear();
                        _editing = true;
                      }
                    },
              child: const Text('Tarik kartuku'),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _other(BuddyOther o) {
    final h = context.hue;
    final actions = switch (o.state) {
      BuddyState.none => FilledButton(
        key: Key('buddy-invite-${o.id}'),
        onPressed: _busy ? null : () => _run(() => _repo.invite(o.id)),
        child: const Text('Ajak'),
      ),
      BuddyState.sent => const StatusPill(label: 'Menunggu jawaban'),
      BuddyState.received => Wrap(
        spacing: 8,
        children: [
          FilledButton(
            key: Key('buddy-accept-${o.requestId}'),
            onPressed: _busy
                ? null
                : () => _run(() => _repo.answer(o.requestId!, accept: true)),
            child: const Text('Terima'),
          ),
          OutlinedButton(
            key: Key('buddy-decline-${o.requestId}'),
            onPressed: _busy
                ? null
                : () => _run(() => _repo.answer(o.requestId!, accept: false)),
            child: const Text('Tolak'),
          ),
        ],
      ),
      BuddyState.matched => Text(
        o.contact.isEmpty
            ? 'Kalian cocok! Dia tidak menitipkan kontak, jadi ketemuan langsung di lokasi.'
            : 'Kalian cocok! Kontaknya: ${o.contact}',
        key: Key('buddy-contact-${o.id}'),
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    };
    return SoftCard(
      borderColor: o.state == BuddyState.matched ? h.mint : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  o.alias,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (o.state == BuddyState.received)
                const StatusPill(label: 'Mengajakmu'),
            ],
          ),
          if (o.note.isNotEmpty) Text(o.note),
          const SizedBox(height: 10),
          actions,
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: Key('buddy-report-${o.id}'),
              onPressed: _busy
                  ? null
                  : () async {
                      if (await _confirm(
                        'Laporkan kartu ini?',
                        'Kartunya tidak akan tampil lagi untukmu. Tiga laporan dari orang berbeda menyembunyikannya untuk semua.',
                        'Laporkan',
                      )) {
                        await _run(() => _repo.report(o.id));
                      }
                    },
              child: const Text('Laporkan'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final board = widget.board;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          'Datang bareng lebih seru. Buat kartu dengan nama panggilan, lalu ajak orang yang '
          'juga mencari teman di sesi ini. Kalian hanya bertukar kontak kalau sama-sama setuju.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        if (_editing || board.mine == null) _form() else _mine(board.mine!),
        const SizedBox(height: 20),
        if (board.mine == null)
          Text(
            board.othersCount == 0
                ? 'Belum ada yang membuka kartu di sesi ini. Jadilah yang pertama!'
                : '${board.othersCount} orang lain sudah mencari teman. Buat kartumu untuk melihat mereka.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else ...[
          const SectionHeader(eyebrow: 'Calon teman'),
          const SizedBox(height: 10),
          if (board.others.isEmpty)
            Text(
              'Belum ada kartu lain. Kembali lagi nanti.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          for (final o in board.others) ...[
            _other(o),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}
