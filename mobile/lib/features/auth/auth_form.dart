import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/format/wib.dart';
import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/scene.dart';
import '../onboarding/onboarding_widgets.dart';

/// Kerangka bersama layar masuk, daftar, dan verifikasi: adegan kampus di atas, formulir di bawah.
class AuthForm extends StatelessWidget {
  const AuthForm({
    super.key,
    required this.title,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
    this.subtitle,
    this.error,
    this.busy = false,
    this.footer,
    this.step,
    this.tip,
  });

  final String title;
  final String? subtitle;
  final List<Widget> fields;
  final String submitLabel;
  final VoidCallback? onSubmit;
  final String? error;
  final bool busy;
  final Widget? footer;

  /// Langkah menuju Tri Quest (0 sampai 2); kosong untuk layar masuk.
  final int? step;

  /// Satu kalimat dari Tri yang menjelaskan layar ini.
  final String? tip;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    final mood = SceneMood.fromHour(wibHour(context.read<Clock>()()));
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          CampusScene(
            mood: mood,
            paper: h.paper,
            people: [
              AvatarSpec.fromSeed(4),
              AvatarSpec.fromSeed(1),
              AvatarSpec.fromSeed(2),
              AvatarSpec.fromSeed(5),
              AvatarSpec.fromSeed(8),
            ],
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (step != null) ...[
                        const SizedBox(height: 16),
                        OnboardingSteps(current: step!),
                        const SizedBox(height: 18),
                      ],
                      Semantics(
                        header: true,
                        child: Text(title, style: text.headlineMedium),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          subtitle!,
                          style: text.bodyLarge?.copyWith(color: h.muted),
                        ),
                      ],
                      if (tip != null) ...[
                        const SizedBox(height: 14),
                        TriTip(tip!),
                      ],
                      const SizedBox(height: 20),
                      ...fields,
                      if (error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: h.coral.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: h.coral, width: 1.5),
                          ),
                          child: Text(error!, style: text.bodyMedium),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        key: const Key('submit'),
                        onPressed: busy ? null : onSubmit,
                        child: busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(submitLabel),
                      ),
                      if (footer != null) ...[
                        const SizedBox(height: 12),
                        footer!,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
