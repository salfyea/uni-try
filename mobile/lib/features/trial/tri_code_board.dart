import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/trial_lesson.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import 'tri_code_engine.dart';

const blockLabels = {
  'maju': 'Maju',
  'kiri': 'Belok kiri',
  'kanan': 'Belok kanan',
  'ulangi3': 'Ulangi 3x',
};

/// Papan Tri Code: susun blok, jalankan, lihat Tri berjalan. [onWin] dipanggil sekali saat berhasil.
class TriCodeBoard extends StatefulWidget {
  const TriCodeBoard({super.key, required this.step, required this.onWin});
  final BlocksStep step;
  final VoidCallback onWin;

  @override
  State<TriCodeBoard> createState() => _TriCodeBoardState();
}

class _TriCodeBoardState extends State<TriCodeBoard> {
  final _program = <String>[];
  TriCodeRun? _run;
  int _shown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _execute() {
    final run = runTriCode(widget.step.grid, _program);
    _timer?.cancel();
    setState(() {
      _run = run;
      _shown = PixelMotion.of(context) ? 0 : run.trace.length - 1;
    });
    if (_shown < run.trace.length - 1) {
      _timer = Timer.periodic(const Duration(milliseconds: 300), (t) {
        if (!mounted || _shown >= run.trace.length - 1) {
          t.cancel();
          return;
        }
        setState(() => _shown++);
      });
    }
    if (run.won) widget.onWin();
  }

  void _reset() {
    _timer?.cancel();
    setState(() {
      _program.clear();
      _run = null;
      _shown = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final grid = widget.step.grid;
    final run = _run;
    final tri = run == null ? null : run.trace[_shown];
    final full = _program.length >= widget.step.maxBlocks;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Susun blok agar Tri sampai ke bendera (maks ${widget.step.maxBlocks} blok).',
        ),
        const SizedBox(height: 12),
        Semantics(
          label: 'Peta Tri Code ${grid.length} baris',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var r = 0; r < grid.length; r++)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var c = 0; c < grid[r].length; c++)
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: grid[r][c] == '#' ? h.ink : h.sunken,
                          border: Border.all(color: h.line),
                        ),
                        child: (tri ?? _start(grid)) == (r, c)
                            ? PixelSprite(Sprites.triIdle, pixel: 1.5)
                            : grid[r][c] == 'F'
                            ? PixelSprite(Sprites.flag, pixel: 3)
                            : null,
                      ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in widget.step.allowed)
              OutlinedButton(
                key: Key('block-$b'),
                onPressed: full ? null : () => setState(() => _program.add(b)),
                child: Text(blockLabels[b] ?? b),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Program kamu (ketuk blok untuk menghapus):',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (_program.isEmpty) const Text('Belum ada blok.'),
            for (var i = 0; i < _program.length; i++)
              InputChip(
                key: ValueKey('program-$i'),
                label: Text(
                  '${i + 1}. ${blockLabels[_program[i]] ?? _program[i]}',
                ),
                onPressed: () => setState(() => _program.removeAt(i)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton.tonal(
              key: const Key('tricode-run'),
              onPressed: _program.isEmpty ? null : _execute,
              child: const Text('Jalankan'),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const Key('tricode-reset'),
              onPressed: _reset,
              child: const Text('Ulang'),
            ),
          ],
        ),
        if (run != null) ...[
          const SizedBox(height: 8),
          Text(
            run.won ? 'Tri sampai bendera!' : run.reason!,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ],
      ],
    );
  }

  (int, int) _start(List<String> grid) {
    for (var r = 0; r < grid.length; r++) {
      final c = grid[r].indexOf('S');
      if (c >= 0) return (r, c);
    }
    return (0, 0);
  }
}
