import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../ui/palette.dart';
import 'auth_controller.dart';
import 'auth_form.dart';

/// Server menolak kode baru dalam 60 detik setelah yang terakhir.
const resendCooldown = 60;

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
  Timer? _timer;
  int _wait = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _wait = resendCooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final h = context.hue;
    return AuthForm(
      title: 'Verifikasi email',
      step: 1,
      tip: 'Kodenya sudah meluncur ke inbox kampusmu. Berlaku 10 menit.',
      busy: auth.busy,
      error: auth.error,
      submitLabel: 'Verifikasi',
      onSubmit: () => auth.verify(_code.text),
      fields: [
        Text(
          'Kode 6 digit sudah dikirim ke ${auth.pendingEmail ?? 'email kamu'}.',
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('code'),
          controller: _code,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: 6,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autofillHints: const [AutofillHints.oneTimeCode],
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => auth.verify(_code.text),
          style: Type.pixelTitle(h.ink, size: 30).copyWith(letterSpacing: 14),
          decoration: const InputDecoration(
            labelText: 'Kode verifikasi',
            counterText: '',
          ),
        ),
        const SizedBox(height: 10),
        // Enam petak yang terisi seiring kode diketik.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 6; i++)
              Container(
                key: Key('code-slot-$i'),
                width: 22,
                height: 8,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                color: i < _code.text.length ? h.forest : h.line,
              ),
          ],
        ),
      ],
      footer: Column(
        children: [
          TextButton(
            key: const Key('resend'),
            onPressed: auth.busy || auth.pendingEmail == null || _wait > 0
                ? null
                : () async {
                    final sent = await auth.resendOtp();
                    if (!context.mounted) return;
                    if (sent) {
                      _startCooldown();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Cek email untuk kode baru.'),
                        ),
                      );
                    }
                  },
            child: Text(
              _wait > 0 ? 'Kirim ulang dalam $_wait dtk' : 'Kirim ulang kode',
            ),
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
