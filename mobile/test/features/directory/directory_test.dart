import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitry/core/api/api_client.dart';
import 'package:unitry/data/directory_repository.dart';
import 'package:unitry/features/directory/directory_controller.dart';
import 'package:unitry/models/directory.dart';
import 'package:unitry/ui/cards.dart';

import '../../support/app_harness.dart';
import '../../support/fixtures.dart';
import '../../support/test_store.dart';

Map<String, dynamic> org(Map<String, dynamic> extra) => {
  'id': 'x',
  'name': 'Unit X',
  'type': 'UKM',
  'group': 'Seni budaya',
  'summary': 'Ringkasan',
  'guide_id': 'panduan-ukm',
  ...extra,
};

void main() {
  group('model', () {
    test('hanya tautan https dengan host yang dipakai', () {
      final o = DirectoryOrg.fromJson(
        org({
          'ig': 'http://instagram.com/x',
          'sources': [
            'https://km.itb.ac.id/x',
            'http://tidak-aman.example',
            'javascript:alert(1)',
            'https://',
            'bukan tautan',
            42,
          ],
        }),
      );
      expect(o.instagram, isNull);
      expect(o.sources, ['https://km.itb.ac.id/x']);
      expect(
        DirectoryOrg.fromJson(org({'ig': 'https://instagram.com/x'})).instagram,
        'https://instagram.com/x',
      );
    });

    test('kolom opsional yang hilang tidak membuat gagal', () {
      final o = DirectoryOrg.fromJson({'id': 'a', 'name': 'A'});
      expect([o.type, o.group, o.summary], ['', '', '']);
      expect(o.topics, isEmpty);
      expect(o.sources, isEmpty);
      final d = Directory.fromJson({});
      expect(d.orgs, isEmpty);
      expect(d.committees, isEmpty);
      expect(d.guides, isEmpty);
    });

    test('data contoh terbaca penuh, termasuk panduan dan kepanitiaan', () {
      final d = Directory.fromJson(
        fixture('itb_catalog') as Map<String, dynamic>,
      );
      expect(d.orgs, isNotEmpty);
      expect(d.committees, isNotEmpty);
      for (final o in d.orgs) {
        expect(d.guides, contains(o.guideId), reason: o.name);
        expect(
          o.sources.every((s) => s.startsWith('https://')),
          isTrue,
          reason: o.name,
        );
      }
      expect(d.committees.any((c) => !c.isClosed), isTrue);
    });
  });

  group('repository', () {
    test('mode contoh mencari semua kata di semua kolom, tanpa membedakan huruf besar', () async {
      final repo = FakeDirectoryRepository(await testStore());
      final all = await repo.search('');
      expect(all.orgs.length, greaterThan(10));
      final word = all.orgs.first.name.split(' ').first.toUpperCase();
      final found = await repo.search('  $word ');
      expect(found.orgs, isNotEmpty);
      expect(found.orgs.length, lessThanOrEqualTo(all.orgs.length));
      expect((await repo.search('zzzz-tidak-ada')).orgs, isEmpty);
      expect((await repo.search('ukm tidak-ada')).orgs, isEmpty);
      // Panduan yang dikembalikan hanya milik hasil pencarian.
      final guideIds = {
        for (final o in found.orgs) o.guideId,
        for (final c in found.committees) c.guideId,
      };
      expect(found.guides.keys.toSet(), guideIds);
    });

    test(
      'http memanggil endpoint dan hanya mengirim q yang tidak kosong',
      () async {
        final queries = <Map<String, String>>[];
        final repo = HttpDirectoryRepository(
          ApiClient(
            baseUrl: Uri.parse('https://api.test'),
            client: MockClient((req) async {
              expect(req.url.path, '/api/itb-catalog');
              queries.add(req.url.queryParameters);
              // Data aslinya berisi huruf seperti "ñ", jadi dikirim sebagai UTF-8.
              return http.Response.bytes(
                utf8.encode(jsonEncode(fixture('itb_catalog'))),
                200,
              );
            }),
            readToken: () async => 't',
          ),
        );
        await repo.search('   ');
        await repo.search(' robot ');
        expect(queries, [
          <String, String>{},
          {'q': 'robot'},
        ]);
      },
    );
  });

  group('controller', () {
    test(
      'penyaring jenis memisahkan UKM, HMPS, lainnya, dan kepanitiaan',
      () async {
        final c = DirectoryController(
          FakeDirectoryRepository(await testStore()),
        );
        await Future<void>.delayed(Duration.zero);
        final d = Directory.fromJson(
          fixture('itb_catalog') as Map<String, dynamic>,
        );
        expect(c.orgsOf(d), d.orgs);
        expect(c.committeesOf(d), d.committees);

        c.setFilter(DirectoryFilter.ukm);
        expect(c.orgsOf(d).every((o) => o.type == 'UKM'), isTrue);
        expect(c.committeesOf(d), isEmpty);

        c.setFilter(DirectoryFilter.other);
        expect(
          c.orgsOf(d).every((o) => o.type != 'UKM' && o.type != 'HMPS'),
          isTrue,
        );

        c.setFilter(DirectoryFilter.committee);
        expect(c.orgsOf(d), isEmpty);
        expect(c.committeesOf(d), d.committees);
        c.dispose();
      },
    );

    test(
      'jawaban lama yang datang terlambat tidak menimpa pencarian terbaru',
      () async {
        final first = Completer<Directory>();
        final repo = _Scripted([
          first.future,
          Future.value(const Directory(orgs: [], committees: [], guides: {})),
        ]);
        final c = DirectoryController(repo);
        c.search('baru');
        await Future<void>.delayed(
          DirectoryController.debounce + const Duration(milliseconds: 50),
        );
        first.complete(
          Directory.fromJson(fixture('itb_catalog') as Map<String, dynamic>),
        );
        await Future<void>.delayed(Duration.zero);
        expect((c.state as dynamic).value.orgs, isEmpty);
        c.dispose();
      },
    );
  });

  group('layar', () {
    testWidgets('mencari, membuka rincian, dan membuka tautan sumber', (
      tester,
    ) async {
      final opened = <Uri>[];
      await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/directory',
        openLink: (uri) async {
          opened.add(uri);
          return true;
        },
      );
      final d = Directory.fromJson(
        fixture('itb_catalog') as Map<String, dynamic>,
      );
      final target = d.orgs.firstWhere((o) => o.sources.isNotEmpty);
      expect(find.text('Direktori ITB'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('directory-search')),
        target.name,
      );
      await tester.pump(DirectoryController.debounce);
      await tester.pumpAndSettle();
      // Teks yang sama juga ada di kolom pencarian, jadi ketuk kartunya.
      await tester.tap(find.widgetWithText(ListingCard, target.name).first);
      await tester.pumpAndSettle();
      expect(find.text('Cara bergabung'), findsOneWidget);

      final source = find.widgetWithText(
        OutlinedButton,
        target.sources.length == 1 ? 'Sumber resmi' : 'Sumber 1',
      );
      await tester.ensureVisible(source);
      await tester.pumpAndSettle();
      await tester.tap(source);
      await tester.pump();
      expect(opened.first.toString(), target.sources.first);
    });

    testWidgets(
      'pencarian tanpa hasil mengatakannya dan tombol Kepanitiaan menampilkan panitia',
      (tester) async {
        await pumpApp(tester, auth: await signedIn(), initial: '/directory');
        await tester.enterText(
          find.byKey(const Key('directory-search')),
          'zzzz-tidak-ada',
        );
        await tester.pump(DirectoryController.debounce);
        await tester.pumpAndSettle();
        expect(find.textContaining('Tidak ada yang cocok'), findsOneWidget);

        await tester.enterText(find.byKey(const Key('directory-search')), '');
        await tester.pump(DirectoryController.debounce);
        await tester.pumpAndSettle();
        final chip = find.widgetWithText(ChoiceChip, 'Kepanitiaan');
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(find.text('Organisasi'), findsNothing);
        expect(find.text('Kepanitiaan'), findsWidgets);
      },
    );

    testWidgets('Beranda membuka direktori dan tombol kembali berfungsi', (
      tester,
    ) async {
      final h = await pumpApp(tester, auth: await signedIn());
      await tester.ensureVisible(find.text('UKM & komunitas ITB'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UKM & komunitas ITB'));
      await tester.pumpAndSettle();
      expect(h.location, '/directory');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(h.location, '/home');
    });
  });
}

class _Scripted implements DirectoryRepository {
  _Scripted(this._answers);
  final List<Future<Directory>> _answers;
  int _i = 0;

  @override
  Future<Directory> search(String q) => _answers[_i++];
}
