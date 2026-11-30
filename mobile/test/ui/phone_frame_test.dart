import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/ui/phone_frame.dart';
import 'package:unitry/ui/theme.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildTheme(Brightness.light),
  home: Scaffold(body: child),
);

void main() {
  Future<void> size(WidgetTester t, double w, double h) async {
    t.view.physicalSize = Size(w, h);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  testWidgets('a wide screen shows one phone-width column', (t) async {
    await size(t, 1400, 800);
    await t.pumpWidget(
      _host(
        const PhoneFrame(
          enabled: true,
          child: SizedBox.expand(key: Key('page')),
        ),
      ),
    );
    expect(t.getSize(find.byKey(const Key('phone-frame'))).width, 430);
    expect(t.getSize(find.byKey(const Key('page'))).width, 430);
  });

  testWidgets('a phone-width screen is left alone', (t) async {
    await size(t, 390, 800);
    await t.pumpWidget(
      _host(
        const PhoneFrame(
          enabled: true,
          child: SizedBox.expand(key: Key('page')),
        ),
      ),
    );
    expect(find.byKey(const Key('phone-frame')), findsNothing);
    expect(t.getSize(find.byKey(const Key('page'))).width, 390);
  });

  testWidgets('outside the web it does nothing', (t) async {
    await size(t, 1400, 800);
    await t.pumpWidget(
      _host(
        const PhoneFrame(
          enabled: false,
          child: SizedBox.expand(key: Key('page')),
        ),
      ),
    );
    expect(find.byKey(const Key('phone-frame')), findsNothing);
  });
}
