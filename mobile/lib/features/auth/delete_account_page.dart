import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'auth_controller.dart';
import 'auth_form.dart';

class DeleteAccountPage extends StatefulWidget {
  const DeleteAccountPage({super.key});

  @override
  State<DeleteAccountPage> createState() => _DeleteAccountPageState();
}

class _DeleteAccountPageState extends State<DeleteAccountPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    context.read<AuthController>().clearError();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    if (!_sent) {
      final sent = await auth.requestDeletionCode(_email.text, _password.text);
      if (sent && mounted) setState(() => _sent = true);
      return;
    }
    final removed = await auth.confirmDeletion(
      _email.text,
      _password.text,
      _code.text,
    );
    if (!mounted || !removed) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Akun sudah dihapus.')));
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return AuthForm(
      title: 'Hapus akun',
      busy: auth.busy,
      error: auth.error,
      submitLabel: _sent ? 'Hapus akun permanen' : 'Kirim kode penghapusan',
      onSubmit: () => _submit(auth),
      fields: [
        const Text('Penghapusan akun dan data pribadi bersifat permanen.'),
        TextField(
          controller: _email,
          enabled: !_sent,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(labelText: 'Email kampus'),
        ),
        TextField(
          controller: _password,
          enabled: !_sent,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Kata sandi'),
        ),
        if (_sent)
          TextField(
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: const InputDecoration(labelText: 'Kode penghapusan'),
          ),
      ],
      footer: _sent
          ? TextButton(
              onPressed: auth.busy
                  ? null
                  : () async {
                      final sent = await auth.requestDeletionCode(
                        _email.text,
                        _password.text,
                      );
                      if (sent && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Cek email untuk kode penghapusan baru.',
                            ),
                          ),
                        );
                      }
                    },
              child: const Text('Kirim ulang kode'),
            )
          : null,
    );
  }
}
