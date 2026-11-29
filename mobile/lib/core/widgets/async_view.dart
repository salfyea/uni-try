import 'package:flutter/material.dart';

import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';
import '../state/async_state.dart';

class AsyncView<T> extends StatelessWidget {
  const AsyncView({
    super.key,
    required this.state,
    required this.builder,
    required this.onRetry,
    this.isEmpty,
    this.emptyText = 'Belum ada data.',
    this.emptyAction,
  });

  final AsyncState<T> state;
  final Widget Function(T value) builder;
  final VoidCallback onRetry;
  final bool Function(T value)? isEmpty;
  final String emptyText;
  final Widget? emptyAction;

  @override
  Widget build(BuildContext context) => switch (state) {
    AsyncLoading() => const PixelLoader(),
    AsyncFailure(:final message) => _Message(
      text: message,
      action: FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
    ),
    AsyncData(:final value) when isEmpty?.call(value) ?? false => _Message(
      text: emptyText,
      action: emptyAction,
    ),
    AsyncData(:final value) => builder(value),
  };
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelSprite(Sprites.triIdle, pixel: 3),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    ),
  );
}
