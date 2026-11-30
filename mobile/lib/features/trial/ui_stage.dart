import 'package:flutter/material.dart';

import '../../models/trial_lesson.dart';
import '../../ui/palette.dart';
import '../../ui/pixel_art.dart';
import '../../ui/sprites.dart';
import '../../ui/widgets.dart';

// Warna layar HP contoh sengaja tetap, juga di tema malam: yang dipelajari
// justru warna teks di atas latar putih.
const _ink = Color(0xFF1C211D);
const _paleInk = Color(0xFFD9D9D2);
const _screen = Color(0xFFFFFFFF);
const _blue = Color(0xFF2E6FC4);
const _green = Color(0xFF1F5E43);

/// Rasio kontras WCAG antara dua warna, dari 1 sampai 21.
double contrastRatio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

// Dibulatkan ke bawah supaya 4,46 tidak tampil sebagai 4,5 yang belum lolos.
String _ratio(double value) =>
    '${((value * 10).floor() / 10).toStringAsFixed(1).replaceAll('.', ',')} banding 1';

/// Layar HP yang diperbaiki pengguna sepanjang kelas UI/UX.
class ScreenDesign {
  static const startInk = 0.1;

  /// Hal yang tidak dibutuhkan untuk mendaftar, dan namanya di daftar perubahan.
  static const distractions = {
    'survei': 'Ajakan isi survei',
    'promo': 'Iklan kaos',
    'sejarah': 'Sejarah panjang UKM',
    'medsos': 'Deretan media sosial',
  };

  final removed = <String>{};
  bool focused = false;
  double ink = startInk;
  bool sunTried = false;

  Color get textColor => Color.lerp(_paleInk, _ink, ink)!;
  double get contrast => contrastRatio(textColor, _screen);
  bool get tidy => removed.length == distractions.length;
  bool get readable => contrast >= 4.5;

  /// Dari 10 orang, berapa yang berhasil daftar. Angka simulasi untuk belajar.
  int get joined =>
      3 + removed.length ~/ 2 + (focused ? 2 : 0) + (readable ? 2 : 0);

  void reset(StageKind kind) {
    switch (kind) {
      case StageKind.declutter:
        removed.clear();
      case StageKind.focus:
        focused = false;
      case StageKind.contrast || StageKind.sun:
        ink = startInk;
      case StageKind.problem || StageKind.recap:
        break;
    }
  }
}

/// Panggung (layar HP) dan penjelasannya. Di layar lebar keduanya berdampingan.
class StageView extends StatefulWidget {
  const StageView({
    super.key,
    required this.spec,
    required this.design,
    required this.onDone,
  });
  final StageSpec spec;
  final ScreenDesign design;
  final VoidCallback onDone;

  @override
  State<StageView> createState() => _StageViewState();
}

class _StageViewState extends State<StageView> {
  String? _feedback;
  bool _sun = false;

  ScreenDesign get _d => widget.design;
  StageKind get _kind => widget.spec.kind;

  void _tap(String id) {
    if (_kind == StageKind.declutter) {
      setState(() {
        if (ScreenDesign.distractions.containsKey(id)) {
          _d.removed.add(id);
          _feedback = _d.tidy
              ? 'Lega! Sekarang yang tersisa cuma yang penting.'
              : 'Sip, itu memang bikin ramai. Masih ada lagi.';
        } else if (id == 'daftar' || id == 'bagikan' || id == 'simpan') {
          _feedback = 'Soal tombol, kita atur di langkah berikutnya.';
        } else {
          _feedback = 'Yang ini dibutuhkan orang buat daftar. Biarkan, ya.';
        }
      });
      if (_d.tidy) widget.onDone();
    } else if (_kind == StageKind.focus) {
      if (_d.focused) return;
      if (id != 'daftar' && id != 'bagikan' && id != 'simpan') return;
      setState(() {
        if (id == 'daftar') {
          _d.focused = true;
          _feedback = 'Pas! Orang membuka layar ini buat daftar, jadi tombol itu yang dibuat paling menonjol.';
        } else {
          _feedback = 'Tombol itu boleh ada, tapi bukan alasan utama orang membuka layar ini. Coba lagi.';
        }
      });
      if (_d.focused) widget.onDone();
    }
  }

  void _setInk(double value) {
    setState(() => _d.ink = value);
    if (_kind == StageKind.contrast && _d.readable) widget.onDone();
  }

  void _setSun(bool value) {
    setState(() {
      _sun = value;
      if (value) _d.sunTried = true;
    });
    if (value) widget.onDone();
  }

  bool get _canReset => switch (_kind) {
    StageKind.declutter => _d.removed.isNotEmpty,
    StageKind.focus => _d.focused,
    StageKind.contrast || StageKind.sun => _d.ink != ScreenDesign.startInk,
    StageKind.problem || StageKind.recap => false,
  };

  List<String> get _changes => switch (_kind) {
    StageKind.declutter => [
      for (final e in ScreenDesign.distractions.entries)
        if (_d.removed.contains(e.key)) '${e.value} hilang',
    ],
    StageKind.focus => [
      if (_d.focused) ...[
        'Daftar jadi tombol utama',
        'Bagikan dan Simpan dibuat kalem',
      ],
    ],
    StageKind.contrast || StageKind.sun => [
      if (_d.ink != ScreenDesign.startInk)
        'Kontras teks sekarang ${_ratio(_d.contrast)}',
    ],
    StageKind.problem || StageKind.recap => const [],
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final stage = _kind == StageKind.recap ? _comparison() : _stage(context);
      final header = _header(context);
      final details = _details(context);
      if (box.maxWidth < 720) {
        // Instruksinya dibaca dulu, baru panggungnya.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            const SizedBox(height: 12),
            stage,
            const SizedBox(height: 4),
            details,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: stage),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [header, details],
            ),
          ),
        ],
      );
    },
  );

  Widget _stage(BuildContext context) {
    final h = context.hue;
    final happy = switch (_kind) {
      StageKind.declutter => _d.tidy,
      StageKind.focus => _d.focused,
      StageKind.contrast => _d.readable,
      StageKind.sun => _d.sunTried && _d.readable,
      StageKind.problem || StageKind.recap => false,
    };
    return SoftCard(
      color: h.sunken,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              PixelSprite(happy ? Sprites.triHappy : Sprites.triIdle, pixel: 2),
              const SizedBox(width: 8),
              Expanded(
                child: Center(
                  child: PhoneMock(
                    design: _d,
                    sun: _sun,
                    onTap:
                        _kind == StageKind.declutter || _kind == StageKind.focus
                        ? _tap
                        : null,
                  ),
                ),
              ),
            ],
          ),
          if (_kind == StageKind.contrast || _kind == StageKind.sun) ...[
            const SizedBox(height: 8),
            _contrastControls(context),
          ],
          const SizedBox(height: 12),
          _Meter(_d.joined),
        ],
      ),
    );
  }

  Widget _contrastControls(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final underSun = contrastRatio(_sunlit(_d.textColor), _screen);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_kind == StageKind.sun)
          SwitchListTile(
            key: const Key('stage-sun'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Bawa ke bawah matahari'),
            value: _sun,
            onChanged: _setSun,
          ),
        Text('Geser buat menebalkan warna teks', style: text.labelLarge),
        Slider(
          key: const Key('stage-contrast'),
          value: _d.ink,
          divisions: 20,
          label: _ratio(_d.contrast),
          semanticFormatterCallback: (_) => 'Kontras ${_ratio(_d.contrast)}',
          onChanged: _setInk,
        ),
        Text('Kontras ${_ratio(_d.contrast)}', style: text.titleMedium),
        Text(
          _d.readable
              ? 'Sudah lewat batas nyaman, yaitu 4,5 banding 1.'
              : 'Belum nyaman. Target minimalnya 4,5 banding 1.',
          style: text.bodySmall,
        ),
        if (_sun)
          Text(
            'Kena silau, rasanya tinggal ${_ratio(underSun)} (simulasi).',
            style: text.bodySmall,
          ),
        if (_sun && _d.ink >= 0.9)
          Text(
            'Sudah paling gelap pun silau tetap menggerus. Makanya jangan mepet batas.',
            style: text.bodySmall,
          ),
      ],
    );
  }

  Widget _comparison() {
    Widget side(String title, ScreenDesign design) => Expanded(
      child: Column(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: PhoneMock(design: design),
          ),
          const SizedBox(height: 8),
          Text('${design.joined} dari 10 berhasil'),
        ],
      ),
    );
    return SoftCard(
      color: context.hue.sunken,
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              side('Sebelum', ScreenDesign()),
              const SizedBox(width: 10),
              side('Buatanmu', _d),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Angka simulasi, buat gambaran saja.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final spec = widget.spec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(spec.title, style: text.titleLarge),
        ),
        const SizedBox(height: 6),
        Text(spec.task, style: text.bodyLarge),
      ],
    );
  }

  Widget _details(BuildContext context) {
    final h = context.hue;
    final spec = widget.spec;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_feedback != null) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: SoftCard(child: Text(_feedback!))),
        ],
        if (_kind == StageKind.recap) ...[
          const SizedBox(height: 12),
          _check('Layar rapi', _d.tidy),
          _check('Satu tombol utama', _d.focused),
          _check('Teks jelas dibaca', _d.readable),
        ],
        if (_changes.isNotEmpty) ...[
          const SizedBox(height: 12),
          const Eyebrow('Yang berubah'),
          const SizedBox(height: 4),
          for (final change in _changes) Text('+ $change'),
        ],
        const SizedBox(height: 12),
        SoftCard(
          color: h.forestSoft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Perlu diketahui'),
              const SizedBox(height: 4),
              Text(spec.tip),
            ],
          ),
        ),
        if (_canReset)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('stage-reset'),
              onPressed: () => setState(() {
                _d.reset(_kind);
                _feedback = null;
              }),
              child: const Text('Ulangi langkah ini'),
            ),
          ),
      ],
    );
  }

  Widget _check(String label, bool done) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Icon(
          done ? Icons.check_box : Icons.check_box_outline_blank,
          size: 20,
          semanticLabel: done ? 'Sudah' : 'Belum',
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(label)),
      ],
    ),
  );
}

class _Meter extends StatelessWidget {
  const _Meter(this.joined);
  final int joined;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AnimatedSwitcher(
          duration: PixelMotion.of(context)
              ? const Duration(milliseconds: 250)
              : Duration.zero,
          child: Text(
            '$joined dari 10 orang berhasil daftar',
            key: ValueKey(joined),
            style: text.titleSmall,
          ),
        ),
        const SizedBox(height: 6),
        PixelBar(value: joined / 10),
        const SizedBox(height: 4),
        Text('Angka simulasi, buat gambaran saja.', style: text.bodySmall),
      ],
    );
  }
}

/// Warna yang tampak saat layar terkena silau.
Color _sunlit(Color color) => Color.lerp(color, _screen, 0.45)!;

/// Layar pendaftaran acara contoh, digambar dari kode.
class PhoneMock extends StatelessWidget {
  const PhoneMock({
    super.key,
    required this.design,
    this.sun = false,
    this.onTap,
  });
  final ScreenDesign design;
  final bool sun;

  /// Diisi bila bagian-bagian layar boleh diketuk.
  final ValueChanged<String>? onTap;

  Color _seen(Color color) => sun ? _sunlit(color) : color;

  Widget _part(String id, Widget child) => onTap == null
      ? child
      : Semantics(
          button: true,
          child: InkWell(
            key: Key('mock-$id'),
            onTap: () => onTap!(id),
            child: child,
          ),
        );

  Widget _box(String id, String label, Color fill) =>
      design.removed.contains(id)
      ? const SizedBox(width: double.infinity)
      : _part(
          id,
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.all(8),
            color: _seen(fill),
            child: Text(
              label,
              style: TextStyle(
                color: _seen(_ink),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );

  Widget _line(String id, String label, {double size = 12, Color? color}) =>
      _part(
        id,
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Text(
            label,
            style: TextStyle(
              color: _seen(color ?? design.textColor),
              fontSize: size,
              fontWeight: size > 14 ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      );

  Widget _button(String id, String label, {required bool primary}) {
    final quiet = design.focused && !primary;
    final fill = design.focused ? _green : _blue;
    return _part(
      id,
      Container(
        height: primary && design.focused ? 44 : 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: quiet ? null : _seen(fill),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: quiet ? _seen(_green) : _screen,
            fontSize: primary && design.focused ? 15 : 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final daftar = _button('daftar', 'Daftar', primary: true);
    final bagikan = _button('bagikan', 'Bagikan', primary: false);
    final simpan = _button('simpan', 'Simpan', primary: false);
    return Semantics(
      container: true,
      label: 'Contoh layar pendaftaran Hunting Foto Sore',
      child: Material(
        color: _screen,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _ink, width: 3),
        ),
        child: SizedBox(
          width: 230,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: AnimatedSize(
              duration: PixelMotion.of(context)
                  ? const Duration(milliseconds: 250)
                  : const Duration(microseconds: 1),
              alignment: Alignment.topCenter,
              child: Column(
                children: [
                  _box(
                    'survei',
                    'Isi survei dulu, yuk!',
                    const Color(0xFFFFB4A8),
                  ),
                  _box(
                    'promo',
                    'PROMO! Kaos angkatan diskon',
                    const Color(0xFFF9D56E),
                  ),
                  _line('judul', 'Hunting Foto Sore', size: 17, color: _ink),
                  _line('jadwal', 'Sabtu, 15.00 di Gerbang Ganesha'),
                  _line('ajakan', 'Pemula boleh ikut. Cukup bawa HP.'),
                  if (!design.removed.contains('sejarah'))
                    _line(
                      'sejarah',
                      'UKM kami berdiri sejak 1998 dengan visi, misi, dan struktur pengurus yang lengkap.',
                      size: 10,
                    ),
                  if (!design.removed.contains('medsos'))
                    _line(
                      'medsos',
                      'IG · TikTok · X · YouTube · LINE',
                      size: 11,
                      color: _blue,
                    ),
                  const SizedBox(height: 8),
                  if (design.focused) ...[
                    SizedBox(width: double.infinity, child: daftar),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(child: bagikan),
                        Expanded(child: simpan),
                      ],
                    ),
                  ] else
                    Row(
                      children: [
                        Expanded(child: daftar),
                        const SizedBox(width: 4),
                        Expanded(child: bagikan),
                        const SizedBox(width: 4),
                        Expanded(child: simpan),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
