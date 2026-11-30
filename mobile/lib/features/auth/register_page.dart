import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import '../onboarding/onboarding_widgets.dart';
import 'auth_controller.dart';
import 'auth_form.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  @override
  void initState() {
    super.initState();
    context.read<AuthController>().clearError();
  }

  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _consent = false;
  bool _hidden = true;
  String? _emailError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit(AuthController auth) async {
    setState(() => _emailError = validateCampusEmail(_email.text));
    if (_emailError != null) return;
    if (await auth.register(_email.text, _password.text) && mounted) {
      context.go('/verify');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    return AuthForm(
      title: 'Daftar',
      subtitle: 'Pakai email kampusmu, lalu verifikasi dengan kode.',
      step: 0,
      tip: 'Cukup email kampus dan kata sandi. Habis ini aku kenalan sama kamu lewat Tri Quest.',
      busy: auth.busy,
      error: auth.error,
      submitLabel: 'Daftar',
      onSubmit: _consent ? () => _submit(auth) : null,
      fields: [
        TextField(
          key: const Key('email'),
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(
            labelText: 'Email kampus',
            hintText: 'nama@ui.ac.id',
            errorText: _emailError,
            errorMaxLines: 2,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('password'),
          controller: _password,
          obscureText: _hidden,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Kata sandi (min. 8 karakter)',
            suffixIcon: IconButton(
              key: const Key('toggle-password'),
              tooltip: _hidden
                  ? 'Tampilkan kata sandi'
                  : 'Sembunyikan kata sandi',
              icon: Icon(
                _hidden
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _hidden = !_hidden),
            ),
          ),
        ),
        const SizedBox(height: 10),
        PasswordMeter(_password.text),
        const SizedBox(height: 16),
        SoftCard(
          color: _consent ? context.hue.forestSoft : null,
          borderColor: _consent ? context.hue.forest : null,
          padding: EdgeInsets.zero,
          child: CheckboxListTile(
            key: const Key('consent'),
            value: _consent,
            onChanged: (v) => setState(() => _consent = v ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 2,
            ),
            title: Text(
              'Saya setuju minat, jadwal, kehadiran, dan refleksi saya dipakai untuk rekomendasi kegiatan. Persetujuan bisa ditarik kapan saja.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ),
      ],
      footer: TextButton(
        onPressed: () => context.go('/login'),
        child: const Text('Sudah punya akun? Masuk'),
      ),
    );
  }
}
