import 'enums.dart';
import 'json.dart';

class Tag {
  const Tag({required this.slug, required this.label, required this.kind});
  final String slug;
  final String label;
  final TagKind kind;

  factory Tag.fromJson(Json j) => Tag(
    slug: j['slug'] as String,
    label: j['label'] as String,
    kind: fromWire(TagKind.values, j['kind']),
  );
}
