import 'package:flutter/widgets.dart';

import 'bootstrap.dart';
import 'core/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(await bootstrap(AppConfig.fromEnvironment()));
}
