import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/state/loader.dart';
import '../../core/widgets/async_view.dart';
import '../../models/persona.dart';
import 'persona_card.dart';

class PersonaPage extends StatelessWidget {
  const PersonaPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) =>
        Loader<Persona?>(context.read<Repositories>().persona.current)..load(),
    child: Scaffold(
      appBar: AppBar(title: const Text('Persona kampus')),
      body: Consumer<Loader<Persona?>>(
        builder: (context, loader, _) => AsyncView(
          state: loader.state,
          onRetry: loader.load,
          isEmpty: (Persona? p) => p == null,
          emptyText: 'Belum ada persona kampus. Mainkan Tri Quest untuk mendapatkannya.',
          emptyAction: FilledButton(
            onPressed: () => context.go('/quest'),
            child: const Text('Mulai Tri Quest'),
          ),
          builder: (Persona? p) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              PersonaCard(p!),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () => context.push('/quest/deep'),
                child: const Text('Perdalam persona'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Clipboard.setData(
                    ClipboardData(
                      text:
                          '${p.name}\n${p.summary}\nKekuatan: ${p.strengths.join(', ')}',
                    ),
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Ringkasan disalin')),
                  );
                },
                child: const Text('Salin ringkasan'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _delete(context, loader),
                child: const Text('Hapus hasilku'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Future<void> _delete(BuildContext context, Loader<Persona?> loader) async {
    final repo = context.read<Repositories>().persona;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Hapus persona?'),
        content: const Text(
          'Hasil persona dihapus dari server. Kamu bisa membuatnya lagi kapan saja.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await repo.delete();
    await loader.load();
  }
}
