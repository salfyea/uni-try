import 'package:flutter/material.dart';

import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import '../avatar/avatar_controller.dart';
import '../avatar/avatar_editor.dart';
import '../progress/progress_controller.dart';
import '../settings/theme_controller.dart';

import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/state/async_state.dart';
import '../../core/widgets/async_view.dart';
import '../../models/enums.dart';
import '../../models/profile.dart';
import '../../models/tag.dart';
import '../auth/auth_controller.dart';
import '../explore/labels.dart';
import '../matchmaker/profile_controller.dart';

const _levelLabels = {
  ExperienceLevel.beginner: 'Pemula',
  ExperienceLevel.intermediate: 'Pernah mencoba',
  ExperienceLevel.advanced: 'Berpengalaman',
};
const _weekdays = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

/// Profil dan preferensi (M14).
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  void initState() {
    super.initState();
    context.read<ProfileController>().ensureTags();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ProfileController>();
    final profile = controller.profile;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          TextButton(
            onPressed: () => context.read<AuthController>().logout(),
            child: const Text('Keluar'),
          ),
        ],
      ),
      body: AsyncView(
        state: controller.tags,
        onRetry: controller.loadTags,
        builder: (List<Tag> tags) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const _CharacterCard(),
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonal(
                onPressed: () => context.push('/quiz'),
                child: const Text('Ubah preferensi'),
              ),
            ),
            const SizedBox(height: 16),
            if (controller.state case AsyncFailure(:final message)) ...[
              Text(message),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: controller.load,
                  child: const Text('Coba lagi'),
                ),
              ),
            ],
            if (profile != null) ..._summary(profile, tags),
            const SizedBox(height: 8),
            const _ThemePicker(),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _managePrivacy(delete: false),
              child: const Text('Tarik persetujuan'),
            ),
            TextButton(
              onPressed: () => _managePrivacy(delete: true),
              child: const Text('Hapus akun'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _managePrivacy({required bool delete}) async {
    final auth = context.read<AuthController>();
    final title = delete ? 'Hapus akun' : 'Tarik persetujuan';
    var password = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: delete
            ? TextField(
                obscureText: true,
                onChanged: (value) => password = value,
                decoration: const InputDecoration(labelText: 'Kata sandi'),
              )
            : const Text(
                'Semua perangkat akan keluar. Kamu masih bisa menghapus akun dari layar masuk.',
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(delete ? 'Hapus permanen' : 'Tarik persetujuan'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final success = delete
        ? await auth.deleteAccount(password)
        : await auth.withdrawConsent();
    if (!success && mounted && auth.error != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(auth.error!)));
    }
  }

  List<Widget> _summary(Profile p, List<Tag> tags) {
    String label(String slug) =>
        tags.where((t) => t.slug == slug).firstOrNull?.label ?? slug;
    Widget section(String title, List<String> values) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(title),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [for (final v in values) Chip(label: Text(v))],
          ),
        ],
      ),
    );
    return [
      section('Minat', p.interests.map(label).toList()),
      if (p.goals.isNotEmpty) section('Tujuan', p.goals.map(label).toList()),
      section('Kampus', [campusLabels[p.campus]!]),
      section('Pengalaman', [_levelLabels[p.experienceLevel]!]),
      section('Durasi maksimal', ['${p.maxDurationMin} menit']),
      section('Waktu kosong', [
        for (final s in p.slots) '${_weekdays[s.weekday]} · ${s.part.wire}',
      ]),
    ];
  }
}

/// Kartu karakter di Profil: avatar, level, dan tombol untuk mengubah tampilan.
class _CharacterCard extends StatelessWidget {
  const _CharacterCard();

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final p = context.watch<ProgressController>().progress;
    final avatar = context.watch<AvatarController>().spec;
    return SoftCard(
      child: Row(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: h.forestSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.bottomCenter,
            child: PixelAvatar(avatar, pixel: 6, semanticLabel: 'Karaktermu'),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Eyebrow('Level ${p.level}'),
                const SizedBox(height: 2),
                Text(p.title, style: Type.pixelTitle(h.ink, size: 22)),
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () => showAvatarEditor(context),
                  child: const Text('Ubah karakter'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Pilihan tampilan: mengikuti perangkat, siang, atau malam.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ThemeController>();
    const labels = {
      ThemeMode.system: 'Ikuti perangkat',
      ThemeMode.light: 'Siang',
      ThemeMode.dark: 'Malam',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Eyebrow('Tampilan'),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in labels.entries)
              ChoiceChip(
                label: Text(e.value),
                selected: controller.mode == e.key,
                showCheckmark: false,
                onSelected: (_) => controller.set(e.key),
              ),
          ],
        ),
      ],
    );
  }
}
