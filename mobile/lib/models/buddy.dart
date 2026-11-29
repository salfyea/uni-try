import 'enums.dart';
import 'json.dart';

/// Kartu "cari teman datang" yang kamu buat sendiri untuk satu sesi.
class BuddyCard {
  const BuddyCard({
    required this.id,
    required this.alias,
    required this.note,
    required this.contact,
  });

  final int id;
  final String alias;
  final String note;

  /// Hanya dilihat pasanganmu setelah kalian berdua setuju.
  final String contact;

  factory BuddyCard.fromJson(Json j) => BuddyCard(
    id: j['id'] as int,
    alias: j['alias'] as String,
    note: (j['note'] as String?) ?? '',
    contact: (j['contact'] as String?) ?? '',
  );
}

enum BuddyState implements Wire {
  none('none'),
  sent('sent'),
  received('received'),
  matched('matched');

  const BuddyState(this.wire);
  @override
  final String wire;
}

class BuddyOther {
  const BuddyOther({
    required this.id,
    required this.alias,
    required this.note,
    required this.state,
    required this.contact,
    this.requestId,
  });

  final int id;
  final String alias;
  final String note;
  final BuddyState state;

  /// Ada bila [state] adalah `received`: yang dijawab dengan terima atau tolak.
  final int? requestId;

  /// Terisi hanya bila [state] adalah `matched`.
  final String contact;

  factory BuddyOther.fromJson(Json j) => BuddyOther(
    id: j['id'] as int,
    alias: j['alias'] as String,
    note: (j['note'] as String?) ?? '',
    state: fromWire(BuddyState.values, j['state']),
    requestId: j['request_id'] as int?,
    contact: (j['contact'] as String?) ?? '',
  );
}

class BuddyBoard {
  const BuddyBoard({
    required this.mine,
    required this.others,
    required this.othersCount,
  });

  final BuddyCard? mine;
  final List<BuddyOther> others;

  /// Berapa orang lain sudah membuka kartu; daftarnya baru terlihat setelah kamu membuat kartu.
  final int othersCount;

  factory BuddyBoard.fromJson(Json j) => BuddyBoard(
    mine: j['mine'] == null ? null : BuddyCard.fromJson(j['mine'] as Json),
    others: [
      for (final o in (j['others'] as List? ?? const []))
        BuddyOther.fromJson(o as Json),
    ],
    othersCount: (j['others_count'] as int?) ?? 0,
  );
}
