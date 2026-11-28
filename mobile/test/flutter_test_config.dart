import 'dart:async';

import 'package:unitry/ui/pixel_art.dart';

/// Animasi pixel (maskot, awan, api) berjalan terus-menerus; di tes dimatikan
/// supaya `pumpAndSettle` bisa selesai.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  PixelMotion.enabled = false;
  await testMain();
}
