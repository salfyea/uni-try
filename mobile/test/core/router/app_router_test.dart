import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('signed-out user opening /home lands on /login', (tester) async {
    final router = await pumpApp(tester, initial: '/home');
    expect(location(router), '/login');
  });

  testWidgets('signed-in user opening /login lands on /home', (tester) async {
    final auth = fakeAuth();
    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    final router = await pumpApp(tester, auth: auth, initial: '/login');
    expect(location(router), '/home');
  });

  testWidgets('signing out from anywhere returns to /login', (tester) async {
    final auth = fakeAuth();
    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    final router = await pumpApp(tester, auth: auth, initial: '/explore');

    auth.handleUnauthorized();
    await tester.pumpAndSettle();

    expect(location(router), '/login');
  });
}
