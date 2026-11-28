import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../ui/avatar.dart';
import '../../ui/palette.dart';
import '../../ui/widgets.dart';
import 'avatar_controller.dart';

const _hairLabels = {
  HairStyle.short: 'Pendek',
  HairStyle.long: 'Panjang',
  HairStyle.bun: 'Cepol',
  HairStyle.curly: 'Keriting',
};
const _accessoryLabels = {
  Accessory.none: 'Tanpa',
  Accessory.glasses: 'Kacamata',
  Accessory.headphones: 'Headphone',
  Accessory.beanie: 'Kupluk',
  Accessory.ribbon: 'Pita',
};

/// Pembuat karakter: pratinjau langsung, pilihan rambut, warna, baju, dan aksesori.
Future<void> showAvatarEditor(BuildContext context) {
  final controller = context.read<AvatarController>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _Editor(initial: controller.spec, onSave: controller.save),
  );
}

class _Editor extends StatefulWidget {
  const _Editor({required this.initial, required this.onSave});
  final AvatarSpec initial;
  final Future<void> Function(AvatarSpec) onSave;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late AvatarSpec _spec = widget.initial;
  int _shuffles = 0;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: h.forestSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                alignment: Alignment.bottomCenter,
                child: PixelAvatar(
                  _spec,
                  pixel: 8,
                  semanticLabel: 'Pratinjau karakter',
                ),
              ),
            ),
            const SizedBox(height: 16),
            Center(child: Text('Karaktermu', style: text.titleLarge)),
            const SizedBox(height: 16),
            const Eyebrow('Rambut'),
            const SizedBox(height: 8),
            _Choices<HairStyle>(
              labels: _hairLabels,
              selected: _spec.hair,
              onPick: (v) => setState(() => _spec = _spec.copyWith(hair: v)),
            ),
            const SizedBox(height: 14),
            const Eyebrow('Warna rambut'),
            const SizedBox(height: 8),
            _Swatches(
              count: AvatarChoices.hairColors,
              color: AvatarChoices.hair,
              selected: _spec.hairColor,
              label: 'warna rambut',
              onPick: (v) =>
                  setState(() => _spec = _spec.copyWith(hairColor: v)),
            ),
            const SizedBox(height: 14),
            const Eyebrow('Warna kulit'),
            const SizedBox(height: 8),
            _Swatches(
              count: AvatarChoices.skins,
              color: AvatarChoices.skin,
              selected: _spec.skin,
              label: 'warna kulit',
              onPick: (v) => setState(() => _spec = _spec.copyWith(skin: v)),
            ),
            const SizedBox(height: 14),
            const Eyebrow('Baju'),
            const SizedBox(height: 8),
            _Swatches(
              count: AvatarChoices.shirts,
              color: AvatarChoices.shirt,
              selected: _spec.shirt,
              label: 'warna baju',
              onPick: (v) => setState(() => _spec = _spec.copyWith(shirt: v)),
            ),
            const SizedBox(height: 14),
            const Eyebrow('Aksesori'),
            const SizedBox(height: 8),
            _Choices<Accessory>(
              labels: _accessoryLabels,
              selected: _spec.accessory,
              onPick: (v) =>
                  setState(() => _spec = _spec.copyWith(accessory: v)),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(
                      () => _spec = AvatarSpec.fromSeed(
                        DateTime.now().millisecondsSinceEpoch + _shuffles++,
                      ),
                    ),
                    child: const Text('Acak'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      await widget.onSave(_spec);
                      navigator.pop();
                    },
                    child: const Text('Simpan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Choices<T> extends StatelessWidget {
  const _Choices({
    required this.labels,
    required this.selected,
    required this.onPick,
  });
  final Map<T, String> labels;
  final T selected;
  final ValueChanged<T> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final e in labels.entries)
        ChoiceChip(
          label: Text(e.value),
          selected: e.key == selected,
          showCheckmark: false,
          onSelected: (_) => onPick(e.key),
        ),
    ],
  );
}

class _Swatches extends StatelessWidget {
  const _Swatches({
    required this.count,
    required this.color,
    required this.selected,
    required this.onPick,
    required this.label,
  });
  final int count;
  final Color Function(int) color;
  final int selected;
  final ValueChanged<int> onPick;
  final String label;

  @override
  Widget build(BuildContext context) {
    final h = context.hue;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (var i = 0; i < count; i++)
          Semantics(
            button: true,
            selected: i == selected,
            label: '$label ${i + 1}',
            child: GestureDetector(
              onTap: () => onPick(i),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color(i),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: i == selected ? h.ink : h.line,
                    width: i == selected ? 3 : 1.5,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
