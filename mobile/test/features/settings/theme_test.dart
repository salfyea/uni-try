import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/settings/theme_controller.dart';
import 'package:unitry/ui/palette.dart';

import '../../support/app_harness.dart';

void main() {
  test('pilihan tema disimpan dan dibaca kembali', () async {
    final store = MemoryThemeStore();
    final c = ThemeController(store);
    await c.load();
    expect(c.mode, ThemeMode.system);
    await c.set(ThemeMode.dark);
    expect(await store.read(), 'dark');
    final again = ThemeController(store);
    await again.load();
    expect(again.mode, ThemeMode.dark);
  });

  test('nilai tersimpan yang tidak dikenal mengikuti perangkat', () {
    for (final raw in [null, '', 'system', 'neon', 'LIGHT']) {
      expect(ThemeController.decode(raw), ThemeMode.system, reason: '$raw');
    }
    expect(ThemeController.decode('light'), ThemeMode.light);
    expect(ThemeController.decode('dark'), ThemeMode.dark);
  });

  test('penyimpanan yang rusak tidak mengganggu pergantian tema', () async {
    final c = ThemeController(_Broken());
    await c.load();
    await c.set(ThemeMode.light);
    expect(c.mode, ThemeMode.light);
  });

  testWidgets('memilih Malam di Profil langsung mengganti tema aplikasi', (
    tester,
  ) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/profile');
    ThemeData theme() => Theme.of(tester.element(find.byType(Scaffold).first));
    final nightBackdrop = find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).gradient == Hue.nightBackdrop,
    );
    final chip = find.widgetWithText(ChoiceChip, 'Malam');
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(theme().brightness, Brightness.dark);
    expect(theme().scaffoldBackgroundColor, Colors.transparent);
    expect(nightBackdrop, findsWidgets);

    final day = find.widgetWithText(ChoiceChip, 'Siang');
    await tester.ensureVisible(day);
    await tester.pumpAndSettle();
    await tester.tap(day);
    await tester.pumpAndSettle();
    expect(theme().brightness, Brightness.light);
    expect(theme().scaffoldBackgroundColor, Hue.day.paper);
    expect(nightBackdrop, findsNothing);
  });
}

class _Broken implements ThemeStore {
  @override
  Future<String?> read() async => throw StateError('rusak');

  @override
  Future<void> write(String value) async => throw StateError('rusak');
}
