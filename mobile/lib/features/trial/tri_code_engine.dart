typedef Cell = (int row, int col);

class TriCodeRun {
  const TriCodeRun({required this.trace, required this.won, this.reason});

  /// Posisi Tri dari awal sampai berhenti, untuk animasi jalur.
  final List<Cell> trace;
  final bool won;

  /// Penjelasan ramah saat belum berhasil; null bila menang.
  final String? reason;
}

// Urutan searah jarum jam: kanan, bawah, kiri, atas. Tri mulai menghadap kanan.
const _moves = [(0, 1), (1, 0), (0, -1), (-1, 0)];

/// Menjalankan program Tri Code secara deterministik. Grid: `S` mulai, `F` bendera,
/// `#` dinding, `.` jalan. Blok: `maju`, `kiri`, `kanan`, dan `ulangi3` yang
/// mengulang blok sesudahnya tiga kali.
TriCodeRun runTriCode(
  List<String> grid,
  List<String> program, {
  int maxSteps = 50,
}) {
  Cell? find(String ch) {
    for (var r = 0; r < grid.length; r++) {
      final c = grid[r].indexOf(ch);
      if (c >= 0) return (r, c);
    }
    return null;
  }

  final start = find('S'), flag = find('F');
  if (start == null || flag == null) {
    throw const FormatException('Grid butuh tepat satu S dan F');
  }

  final expanded = <String>[];
  for (var i = 0; i < program.length; i++) {
    if (program[i] == 'ulangi3') {
      if (i + 1 < program.length) expanded.addAll(List.filled(3, program[++i]));
    } else {
      expanded.add(program[i]);
    }
  }

  var pos = start;
  var heading = 0;
  final trace = <Cell>[pos];
  for (var step = 0; step < expanded.length; step++) {
    if (step >= maxSteps) {
      return TriCodeRun(trace: trace, won: false, reason: 'Langkah Tri habis');
    }
    switch (expanded[step]) {
      case 'kiri':
        heading = (heading + 3) % 4;
      case 'kanan':
        heading = (heading + 1) % 4;
      case 'maju':
        final next = (pos.$1 + _moves[heading].$1, pos.$2 + _moves[heading].$2);
        if (next.$1 < 0 ||
            next.$1 >= grid.length ||
            next.$2 < 0 ||
            next.$2 >= grid[next.$1].length) {
          return TriCodeRun(
            trace: trace,
            won: false,
            reason: 'Tri keluar dari peta',
          );
        }
        if (grid[next.$1][next.$2] == '#') {
          return TriCodeRun(
            trace: trace,
            won: false,
            reason: 'Tri menabrak dinding',
          );
        }
        pos = next;
        trace.add(pos);
        if (pos == flag) return TriCodeRun(trace: trace, won: true);
    }
  }
  return TriCodeRun(
    trace: trace,
    won: false,
    reason: 'Tri belum sampai bendera',
  );
}
