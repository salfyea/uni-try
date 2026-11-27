import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'auth_controller.dart';
import 'auth_form.dart';

class VerifyPage extends StatefulWidget {
  const VerifyPage({super.key});

  @override
  State<VerifyPage> createState() => _VerifyPageState();
}

class _VerifyPageState extends State<VerifyPage> {
  @override
  void initState() {
    super.initState();
    context.read<AuthController>().clearError();
  }

  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return AuthForm(
      title: 'Verifikasi email',
      busy: auth.busy,
      error: auth.error,
      submitLabel: 'Verifikasi',
      onSubmit: () => auth.verify(_code.text),
      fields: [
        Text(
          'Kode 6 digit sudah dikirim ke ${auth.pendingEmail ?? 'email kamu'}.',
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('code'),
          controller: _code,
          keyboardType: TextInputType.number,
          maxLength: 6,
          autofillHints: const [AutofillHints.oneTimeCode],
          decoration: const InputDecoration(labelText: 'Kode verifikasi'),
        ),
      ],
      footer: Column(
        children: [
          TextButton(
            onPressed: auth.busy || auth.pendingEmail == null
                ? null
                : () async {
                    final sent = await auth.resendOtp();
                    if (sent && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Cek email untuk kode baru.'),
                        ),
                      );
                    }
                  },
            child: const Text('Kirim ulang kode'),
          ),
          TextButton(
            onPressed: () => context.go('/register'),
            child: const Text('Ganti email'),
          ),
        ],
      ),
    );
  }
}
