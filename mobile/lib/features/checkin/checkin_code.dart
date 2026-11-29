typedef BoothCode = ({int boothId, String code});

typedef CheckinCode = ({int sessionId, String code});

final _pattern = RegExp(r'^unitry:checkin:(\d+):([A-Za-z0-9]+)$');

/// Isi QR yang ditampilkan fasilitator: `unitry:checkin:<session_id>:<code>`.
CheckinCode? parseCheckinCode(String raw) {
  final m = _pattern.firstMatch(raw.trim());
  final id = m == null ? null : int.tryParse(m.group(1)!);
  if (id == null) return null;
  return (sessionId: id, code: m!.group(2)!);
}

final _boothPattern = RegExp(r'^unitry:booth:(\d+):([A-Za-z0-9]+)$');

/// Isi QR booth Open House Unit: `unitry:booth:<booth_id>:<code>`.
BoothCode? parseBoothCode(String raw) {
  final m = _boothPattern.firstMatch(raw.trim());
  final id = m == null ? null : int.tryParse(m.group(1)!);
  if (id == null) return null;
  return (boothId: id, code: m!.group(2)!);
}
