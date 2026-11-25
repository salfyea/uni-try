import 'package:flutter/material.dart';

/// Kerangka bersama layar masuk, daftar, dan verifikasi.
class AuthForm extends StatelessWidget {
  const AuthForm({
    super.key,
    required this.title,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
    this.error,
    this.busy = false,
    this.footer,
  });

  final String title;
  final List<Widget> fields;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final String? error;
  final bool busy;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          ...fields,
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('submit'),
            onPressed: busy ? null : onSubmit,
            child: busy
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(submitLabel),
          ),
          if (footer != null) ...[const SizedBox(height: 12), footer!],
        ],
      ),
    ),
  );
}
