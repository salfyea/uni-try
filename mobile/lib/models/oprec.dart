import 'enums.dart';
import 'json.dart';

/// Penyelenggara UniTRY yang sedang membuka rekrutmen.
class OprecItem {
  const OprecItem({
    required this.providerId,
    required this.name,
    required this.type,
    required this.category,
    required this.until,
    this.joinUrl,
  });

  final int providerId;
  final String name;
  final OrganizerType type;
  final String category;

  /// Batas akhir, sudah berupa akhir hari pilihan penyelenggara di WIB (UTC).
  final DateTime until;
  final String? joinUrl;

  /// Hanya tautan https yang boleh dibuka; isinya diisi penyelenggara.
  Uri? get safeJoinUri {
    final uri = joinUrl == null ? null : Uri.tryParse(joinUrl!);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? uri
        : null;
  }

  factory OprecItem.fromJson(Json j) {
    final provider = j['provider'] as Json;
    return OprecItem(
      providerId: provider['id'] as int,
      name: provider['name'] as String,
      type: fromWire(OrganizerType.values, provider['type']),
      category: (j['category'] as String?) ?? '',
      until: parseTime(j['oprec_until']),
      joinUrl: j['join_url'] as String?,
    );
  }
}
