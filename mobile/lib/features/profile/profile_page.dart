import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../onboarding/app_tour.dart';
import '../../core/api/api_exception.dart';
import '../../app.dart';
import '../../core/storage/local_store.dart';
import '../quest/quest_controller.dart';
import '../../core/state/async_state.dart';
import '../../core/widgets/async_view.dart';
import '../../models/enums.dart';
import '../../models/profile.dart';
import '../../models/tag.dart';
import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import '../avatar/avatar_controller.dart';
import '../avatar/avatar_editor.dart';
import '../auth/auth_controller.dart';
import '../explore/labels.dart';
import '../matchmaker/profile_controller.dart';
import '../progress/progress_controller.dart';
import '../settings/theme_controller.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileController>().ensureTags();
      context.read<ProgressController>().load();
    });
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
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                const _CharacterCard(),
                const SizedBox(height: 16),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        eyebrow: 'Matchmaker',
                        title: 'Preferensi kegiatan',
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.tonalIcon(
                          icon: const Icon(Icons.tune, size: 18),
                          onPressed: () => context.push('/quiz'),
                          label: const Text('Ubah preferensi'),
                        ),
                      ),
                      const Divider(),
                      if (controller.state case AsyncFailure(
                        :final message,
                      )) ...[
                        Text(message),
                        TextButton(
                          onPressed: controller.load,
                          child: const Text('Coba lagi'),
                        ),
                      ] else if (profile != null)
                        AsyncView(
                          state: controller.tags,
                          onRetry: controller.loadTags,
                          builder: (List<Tag> tags) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: _summary(profile, tags),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(
                        eyebrow: 'Tri Quest',
                        title: 'Kenali dirimu',
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.auto_stories_outlined),
                        title: const Text('Persona kampus'),
                        onTap: () => context.push('/persona'),
                      ),
                      ListTile(
                        key: const Key('replay-tour'),
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.tour_outlined),
                        title: const Text('Ulangi tur singkat'),
                        onTap: () {
                          context.read<AppTourGate>().restart();
                          context.go('/home');
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.replay),
                        title: const Text('Ulangi Tri Quest'),
                        onTap: () async {
                          await QuestController.clearProgress(
                            context.read<LocalStore>(),
                          );
                          if (context.mounted) context.push('/quest');
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.delete_outline),
                        title: const Text('Hapus jalurku'),
                        onTap: () => _confirmThen(
                          context,
                          title: 'Hapus Peta Jalur?',
                          action: 'Hapus',
                          run: context.read<Repositories>().paths.delete,
                          done: 'Peta Jalur dihapus',
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.block),
                        title: const Text('Cabut izin AI'),
                        subtitle: const Text(
                          'Hasil olahan AI dihapus; persona dan jalur berbasis aturan tetap.',
                        ),
                        onTap: () => _confirmThen(
                          context,
                          title: 'Cabut izin AI?',
                          action: 'Cabut',
                          run: () => context
                              .read<Repositories>()
                              .persona
                              .setConsent(false),
                          done: 'Izin AI dicabut',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const SoftCard(child: _ThemePicker()),
                const SizedBox(height: 16),
                SoftCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SectionHeader(
                        eyebrow: 'Pengaturan',
                        title: 'Privasi dan akun',
                      ),
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const _IconBadge(Icons.privacy_tip_outlined),
                        title: const Text('Tarik persetujuan'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _managePrivacy(delete: false),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const _IconBadge(
                          Icons.delete_outline,
                          destructive: true,
                        ),
                        title: const Text('Hapus akun'),
                        textColor: Theme.of(context).colorScheme.error,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _managePrivacy(delete: true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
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
            children: [
              for (final v in values)
                Chip(label: Text(v), backgroundColor: context.hue.paper),
            ],
          ),
        ],
      ),
    );
    return [
      if (p.interests.isNotEmpty)
        section('Minat', p.interests.map(label).toList()),
      if (p.goals.isNotEmpty) section('Tujuan', p.goals.map(label).toList()),
      for (final (icon, title, value) in [
        (Icons.location_on_outlined, 'Kampus', campusLabels[p.campus]!),
        (Icons.school_outlined, 'Pengalaman', _levelLabels[p.experienceLevel]!),
        (Icons.schedule, 'Durasi maksimal', '${p.maxDurationMin} menit'),
      ])
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: _IconBadge(icon),
          title: Text(title),
          subtitle: Text(value),
        ),
      if (p.formatPrefs.isNotEmpty)
        section('Format kegiatan', [
          for (final f in p.formatPrefs)
            switch (f) {
              FormatPref.smallGroup => 'Kelompok kecil',
              FormatPref.largeGroup => 'Kelompok besar',
              FormatPref.offline => 'Tatap muka',
              FormatPref.online => 'Online',
            },
        ]),
      if (p.slots.isNotEmpty)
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
    final type = Theme.of(context).textTheme;
    return SoftCard(
      color: h.forestSoft,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: h.card,
                  border: Border.all(color: h.line, width: 1.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.bottomCenter,
                child: PixelAvatar(
                  avatar,
                  pixel: 6,
                  semanticLabel: 'Karaktermu',
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow('Level ${p.level}', color: h.forest),
                    const SizedBox(height: 4),
                    Text(p.title, style: type.headlineSmall),
                    const SizedBox(height: 10),
                    PixelBar(value: p.levelFraction, color: h.berry),
                    const SizedBox(height: 6),
                    Text(
                      p.isMaxLevel
                          ? 'Level tertinggi'
                          : '${p.xpForLevel - p.xpIntoLevel} XP ke level ${p.level + 1}',
                      style: type.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: () => showAvatarEditor(context),
                label: const Text('Ubah karakter'),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.book_outlined, size: 18),
                onPressed: () => context.go('/passport'),
                label: const Text('Passport'),
              ),
            ],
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
    const options = {
      ThemeMode.system: ('Ikuti perangkat', Icons.devices_outlined),
      ThemeMode.light: ('Siang', Icons.light_mode_outlined),
      ThemeMode.dark: ('Malam', Icons.dark_mode_outlined),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(eyebrow: 'Pengaturan', title: 'Tampilan'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final e in options.entries)
              ChoiceChip(
                avatar: Icon(e.value.$2, size: 18),
                label: Text(e.value.$1),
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

class _IconBadge extends StatelessWidget {
  const _IconBadge(this.icon, {this.destructive = false});

  final IconData icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: destructive ? h.coral.withValues(alpha: .12) : h.forestSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        icon,
        color: destructive ? Theme.of(context).colorScheme.error : h.forest,
        size: 19,
      ),
    );
  }
}

/// Konfirmasi lalu jalankan aksi data pribadi; hasilnya dikabarkan, termasuk bila gagal.
Future<void> _confirmThen(
  BuildContext context, {
  required String title,
  required String action,
  required Future<void> Function() run,
  required String done,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(action),
        ),
      ],
    ),
  );
  if (ok != true) return;
  try {
    await run();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(errorMessage(e))));
  }
}
