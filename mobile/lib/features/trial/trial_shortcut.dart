import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../models/trial_lesson.dart';

/// Tombol "Coba dulu" ke Trial Class yang topiknya sama. Tidak tampil bila tidak ada.
class TrialShortcut extends StatefulWidget {
  const TrialShortcut({super.key, required this.tags});
  final Iterable<String> tags;

  @override
  State<TrialShortcut> createState() => _TrialShortcutState();
}

class _TrialShortcutState extends State<TrialShortcut> {
  late final Future<TrialLesson?> _match = context
      .read<Repositories>()
      .trials
      .lessons()
      .then(
        (all) => all.where((l) => l.tags.any(widget.tags.contains)).firstOrNull,
      )
      .catchError((_) => null);

  @override
  Widget build(BuildContext context) => FutureBuilder<TrialLesson?>(
    future: _match,
    builder: (context, snapshot) {
      final l = snapshot.data;
      if (l == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: OutlinedButton.icon(
          icon: const Icon(Icons.science_outlined),
          onPressed: () => context.push('/trial/${l.id}'),
          label: Text('Coba dulu: ${l.title} (${l.estMinutes} menit)'),
        ),
      );
    },
  );
}
