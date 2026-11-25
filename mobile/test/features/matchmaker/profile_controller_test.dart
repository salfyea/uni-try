import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/state/async_state.dart';
import 'package:unitry/data/profile_repository.dart';
import 'package:unitry/features/matchmaker/profile_controller.dart';

import '../../support/app_harness.dart';
import '../../support/test_store.dart';

void main() {
  test('loads the profile after sign-in and resets after sign-out', () async {
    final store = await testStore();
    store.put('profile', sampleProfile.toJson());
    final auth = fakeAuth();
    final profile = ProfileController(FakeProfileRepository(store))
      ..follow(auth);

    await auth.login('a@mahasiswa.itb.ac.id', 'rahasia123');
    await pumpEventQueue();
    expect(profile.hasProfile, isTrue);

    await auth.logout();
    await pumpEventQueue();
    expect(profile.state, isA<AsyncLoading>());
    expect(profile.hasProfile, isFalse);
  });

  test('needsQuiz only once we know there is no profile', () async {
    final store = await testStore();
    final profile = ProfileController(FakeProfileRepository(store));
    expect(profile.needsQuiz, isFalse);
    await profile.load();
    expect(profile.needsQuiz, isTrue);
    expect(await profile.save(sampleProfile), isTrue);
    expect(profile.needsQuiz, isFalse);
  });
}
