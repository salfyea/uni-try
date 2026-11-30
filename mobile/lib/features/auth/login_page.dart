import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import 'auth_controller.dart';
import 'auth_form.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  @override
  void initState() {
    super.initState();
    context.read<AuthController>().clearError();
  }

  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return AuthForm(
      title: 'Masuk',
      subtitle: 'Coba satu kegiatan baru, kumpulkan stempelnya.',
      tip:
          'Selamat datang! Masuk dulu, nanti aku antar ke kegiatan yang cocok.',
      busy: auth.busy,
      error: auth.error,
      submitLabel: 'Masuk',
      onSubmit: () async {
        final ok = await auth.login(_email.text, _password.text);
        if (!ok && auth.pendingEmail != null && context.mounted) {
          context.go('/verify');
        }
      },
      fields: [
        if (auth.demo case final demo?) ...[
          SoftCard(
            color: context.hue.forestSoft,
            borderColor: context.hue.forestSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Akun demo'),
                const SizedBox(height: 6),
                Text(
                  '${demo.email}\ndengan kata sandi ${demo.password}',
                  key: const Key('demo-credentials'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('demo-login'),
                  onPressed: auth.busy
                      ? null
                      : () {
                          _email.text = demo.email;
                          _password.text = demo.password;
                          auth.login(demo.email, demo.password);
                        },
                  child: const Text('Masuk dengan akun demo'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ] else if (auth.offersDemoLogin) ...[
          SoftCard(
            color: context.hue.forestSoft,
            borderColor: context.hue.forestSoft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Eyebrow('Akun demo'),
                const SizedBox(height: 6),
                Text(
                  'Mau lihat dulu? Masuk sebagai mahasiswa demo, tanpa daftar.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  key: const Key('demo-login'),
                  onPressed: auth.busy ? null : auth.loginDemo,
                  child: const Text('Masuk dengan akun demo'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        TextField(
          key: const Key('email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Email kampus'),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(labelText: 'Kata sandi'),
        ),
      ],
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextButton(
            onPressed: () => context.go('/register'),
            child: const Text('Belum punya akun? Daftar'),
          ),
        ],
      ),
    );
  }
}
