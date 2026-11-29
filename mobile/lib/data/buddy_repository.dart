import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../models/buddy.dart';
import '../models/json.dart';

abstract class BuddyRepository {
  Future<BuddyBoard> board(int sessionId);

  /// Membuat atau mengubah kartumu. Alias dan catatan tidak boleh memuat tautan, email, atau nomor
  /// telepon; kontak dititipkan terpisah dan baru terbuka setelah kalian saling setuju.
  Future<void> save(
    int sessionId, {
    required String alias,
    required String note,
    required String contact,
  });

  /// Menarik kartu beserta ajakan dan pasanganmu.
  Future<void> withdraw(int sessionId);
  Future<void> invite(int postId);
  Future<void> answer(int requestId, {required bool accept});
  Future<void> report(int postId);
}

class HttpBuddyRepository implements BuddyRepository {
  HttpBuddyRepository(this._api);
  final ApiClient _api;

  @override
  Future<BuddyBoard> board(int sessionId) async => BuddyBoard.fromJson(
    await _api.get('/api/sessions/$sessionId/buddies') as Json,
  );

  @override
  Future<void> save(
    int sessionId, {
    required String alias,
    required String note,
    required String contact,
  }) => _api.put(
    '/api/sessions/$sessionId/buddy',
    body: {'alias': alias, 'note': note, 'contact': contact},
  );

  @override
  Future<void> withdraw(int sessionId) =>
      _api.delete('/api/sessions/$sessionId/buddy');

  @override
  Future<void> invite(int postId) =>
      _api.post('/api/buddy/posts/$postId/request');

  @override
  Future<void> answer(int requestId, {required bool accept}) =>
      _api.put('/api/buddy/requests/$requestId', body: {'accept': accept});

  @override
  Future<void> report(int postId) =>
      _api.post('/api/buddy/posts/$postId/report');
}

/// Dua calon teman contoh: yang satu belum mengajak, yang satu sudah mengajakmu.
class FakeBuddyRepository implements BuddyRepository {
  BuddyCard? _mine;
  final _state = <int, BuddyState>{
    101: BuddyState.none,
    102: BuddyState.received,
  };
  final _reported = <int>{};

  static const _people = {
    101: ('Kucing Oren', 'Baru semester 3, suka robot', '@kucing_oren'),
    102: ('Burung Hantu', 'Biasanya datang sendirian', ''),
  };

  void _requireText(String text) {
    final squeezed = text.toLowerCase().replaceAll(RegExp(r'[\s.\-]'), '');
    if (text.contains('@') ||
        squeezed.contains('http') ||
        squeezed.contains('www') ||
        RegExp(r'\d{7,}').hasMatch(squeezed)) {
      throw const ApiException(
        'Jangan menulis tautan, email, atau nomor telepon di sini. Kontak dititipkan di kolom kontak.',
        status: 400,
      );
    }
  }

  @override
  Future<BuddyBoard> board(int sessionId) async {
    final visible = [
      for (final e in _people.entries)
        if (!_reported.contains(e.key)) e,
    ];
    return BuddyBoard(
      mine: _mine,
      othersCount: visible.length,
      others: _mine == null
          ? const []
          : [
              for (final e in visible)
                BuddyOther(
                  id: e.key,
                  alias: e.value.$1,
                  note: e.value.$2,
                  state: _state[e.key]!,
                  requestId: _state[e.key] == BuddyState.received
                      ? e.key
                      : null,
                  contact: _state[e.key] == BuddyState.matched
                      ? e.value.$3
                      : '',
                ),
            ],
    );
  }

  @override
  Future<void> save(
    int sessionId, {
    required String alias,
    required String note,
    required String contact,
  }) async {
    if (alias.trim().isEmpty || alias.trim().length > 24) {
      throw const ApiException('invalid alias', status: 400);
    }
    _requireText(alias);
    _requireText(note);
    _mine = BuddyCard(
      id: 1,
      alias: alias.trim(),
      note: note.trim(),
      contact: contact.trim(),
    );
  }

  @override
  Future<void> withdraw(int sessionId) async {
    _mine = null;
    _state
      ..[101] = BuddyState.none
      ..[102] = BuddyState.received;
  }

  @override
  Future<void> invite(int postId) async {
    if (_mine == null) {
      throw const ApiException(
        'Buat kartumu dulu sebelum mengajak orang lain.',
        status: 409,
      );
    }
    _state[postId] = BuddyState.sent;
  }

  @override
  Future<void> answer(int requestId, {required bool accept}) async {
    if (accept) {
      _state[requestId] = BuddyState.matched;
    } else {
      // Yang ditolak tidak ditawarkan lagi.
      _reported.add(requestId);
    }
  }

  @override
  Future<void> report(int postId) async => _reported.add(postId);
}
