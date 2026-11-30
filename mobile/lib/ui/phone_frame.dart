import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'palette.dart';

/// Di layar lebar (peramban desktop atau tablet) aplikasi tampil sebagai satu kolom selebar
/// ponsel di tengah, supaya susunannya sama dengan di HP dan tidak melebar jadi jarang-jarang.
/// Di ponsel dan di aplikasi biasa widget ini tidak mengubah apa pun.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({
    super.key,
    required this.child,
    bool? enabled,
    this.width = 430,
    this.breakpoint = 560,
  }) : enabled = enabled ?? kIsWeb;

  final Widget child;
  final bool enabled;

  /// Lebar kolom ponsel pada layar lebar.
  final double width;

  /// Layar selebar ini atau lebih sempit dibiarkan penuh.
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final media = MediaQuery.of(context);
    if (media.size.width <= breakpoint) return child;
    final hue = context.hue;
    // Tinggi kolom dibatasi seperti ponsel, jadi di monitor lebar kolomnya tetap proporsional.
    final tall = media.size.height > 1000 ? 960.0 : media.size.height;
    final framed = media.size.height > 1000;
    final inner = MediaQuery(
      data: media.copyWith(size: Size(width, tall)),
      child: ClipRect(child: child),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: hue.sunken,
        gradient: Theme.of(context).brightness == Brightness.dark
            ? Hue.nightBackdrop
            : null,
      ),
      child: Center(
        child: Container(
          key: const Key('phone-frame'),
          width: width,
          height: tall,
          decoration: BoxDecoration(
            color: hue.paper,
            borderRadius: BorderRadius.circular(framed ? 28 : 0),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 32,
                offset: Offset(0, 8),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(framed ? 28 : 0),
            border: Border.symmetric(
              vertical: BorderSide(color: hue.line, width: 2),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: inner,
        ),
      ),
    );
  }
}
