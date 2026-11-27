import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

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
        ElevatedButton.icon(
          key: const Key('sso_itb_button'),
          onPressed: auth.busy
              ? null
              : () async {
                  if (kIsWeb) {
                    final uri = Uri.base.resolve('/api/auth/sso/itb?next=/app');
                    await launchUrl(uri, webOnlyWindowName: '_self');
                  } else {
                    await auth.loginWithSsoItb();
                  }
                },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF003B73),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          icon: const Icon(Icons.school, size: 20),
          label: const Text(
            'Masuk dengan Akun ITB (SSO)',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        if (kIsWeb) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('sso_itb_demo_button'),
            onPressed: auth.busy
                ? null
                : () async {
                    final uri = Uri.base.resolve(
                      '/api/auth/sso/itb/callback?code=DEMO&next=/app',
                    );
                    await launchUrl(uri, webOnlyWindowName: '_self');
                  },
            icon: const Icon(Icons.bolt, size: 18, color: Color(0xFF215744)),
            label: const Text('1-Click Coba SSO ITB (Akun Demo)'),
          ),
        ],
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(child: Divider()),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'atau dengan email',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
              Expanded(child: Divider()),
            ],
          ),
        ),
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
          // Belum tersambung ke penyedia identitas kampus, jadi tidak bisa ditekan.
          const OutlinedButton(
            key: Key('sso'),
            onPressed: null,
            child: Text('Masuk dengan SSO kampus (segera hadir)'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => context.go('/register'),
            child: const Text('Belum punya akun? Daftar'),
          ),
          TextButton(
            onPressed: () => context.push('/delete-account'),
            child: const Text('Hapus akun tanpa masuk'),
          ),
        ],
      ),
    );
  }
}
