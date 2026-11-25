typedef CheckinCode = ({int sessionId, String code});

final _pattern = RegExp(r'^unitry:checkin:(\d+):([A-Za-z0-9]+)$');

/// Isi QR yang ditampilkan fasilitator: `unitry:checkin:<session_id>:<code>`.
CheckinCode? parseCheckinCode(String raw) {
  final m = _pattern.firstMatch(raw.trim());
  if (m == null) return null;
  return (sessionId: int.parse(m.group(1)!), code: m.group(2)!);
}
