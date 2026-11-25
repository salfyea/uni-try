import 'package:flutter/widgets.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Tampilan pemindai QR; diganti di tes agar tidak butuh kamera.
typedef CodeScanner = Widget Function(ValueChanged<String> onCode);

Widget cameraScanner(ValueChanged<String> onCode) => MobileScanner(
  onDetect: (capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null) onCode(raw);
    }
  },
);
