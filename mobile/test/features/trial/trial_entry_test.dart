import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('an activity with a matching class offers to try first', (
    tester,
  ) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/activities/1',
    );
    await tester.tap(find.textContaining('Coba dulu: Logika robot'));
    await tester.pumpAndSettle();
    expect(h.location, '/trial/2');
  });

  testWidgets('no class, no button', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/activities/3');
    expect(find.textContaining('Coba dulu:'), findsNothing);
  });

  testWidgets('an organizer page offers its topic class', (tester) async {
    await pumpApp(tester, auth: await signedIn(), initial: '/providers/2');
    expect(
      find.textContaining('Coba dulu: Kenalan dengan UI/UX'),
      findsOneWidget,
    );
  });

  testWidgets('explore links to all trial classes', (tester) async {
    final h = await pumpApp(
      tester,
      auth: await signedIn(),
      initial: '/explore',
    );
    await tester.tap(find.byTooltip('Coba dulu'));
    await tester.pumpAndSettle();
    expect(h.location, '/trial');
  });
}
