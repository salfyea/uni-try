typedef Json = Map<String, dynamic>;

DateTime parseTime(Object? raw) => DateTime.parse(raw as String).toUtc();
DateTime? parseTimeOrNull(Object? raw) => raw == null ? null : parseTime(raw);
List<String> stringList(Object? raw) =>
    (raw as List? ?? const []).cast<String>();
