import 'json.dart';

class User {
  const User({required this.id, required this.email});
  final int id;
  final String email;

  factory User.fromJson(Json j) =>
      User(id: j['id'] as int, email: j['email'] as String);
}
