import 'package:flutter/material.dart';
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
          ],
        ),
      ),
    );
  }

  List<Widget> _summary(Profile p, List<Tag> tags) {
    String label(String slug) =>
        tags.where((t) => t.slug == slug).firstOrNull?.label ?? slug;
    Widget section(String title, List<String> values) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.labelLarge),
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
