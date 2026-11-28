import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/state/async_state.dart';
import 'package:unitry/core/widgets/async_view.dart';
import 'package:unitry/ui/widgets.dart';

Widget host(AsyncState<List<int>> state, {VoidCallback? onRetry}) =>
    MaterialApp(
      home: AsyncView<List<int>>(
        state: state,
        onRetry: onRetry ?? () {},
        isEmpty: (v) => v.isEmpty,
        emptyText: 'Kosong',
        builder: (v) => Text('data ${v.length}'),
      ),
    );

void main() {
  testWidgets('shows the hopping mascot while loading', (tester) async {
    await tester.pumpWidget(host(const AsyncLoading()));
    expect(find.byType(PixelLoader), findsOneWidget);
  });

  testWidgets('shows the message and retries on failure', (tester) async {
    var retried = 0;
    await tester.pumpWidget(
      host(const AsyncFailure('Gagal memuat'), onRetry: () => retried++),
    );

    expect(find.text('Gagal memuat'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    expect(retried, 1);
  });

  testWidgets('shows the empty text for empty data', (tester) async {
    await tester.pumpWidget(host(const AsyncData([])));
    expect(find.text('Kosong'), findsOneWidget);
  });

  testWidgets('builds the data', (tester) async {
    await tester.pumpWidget(host(const AsyncData([1, 2])));
    expect(find.text('data 2'), findsOneWidget);
  });
}
