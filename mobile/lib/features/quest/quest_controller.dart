import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app.dart';
import '../../core/api/api_exception.dart';
import '../../core/storage/local_store.dart';
import '../../models/enums.dart';
import '../../models/persona.dart';
import '../../models/profile.dart';
import '../../models/recommendation.dart';
import '../matchmaker/profile_controller.dart';

enum QuestStep {
  greet,
  bubbles,
  tryIt,
  cards,
  logistics,
  consent,
  thinking,
  reveal,
}

const maxInterests = 4;
const maxGoals = 2;
const logisticsScreens = 5; // kampus, pengalaman, jadwal, format, durasi

/// Mesin Tri Quest. Kemajuan disimpan di perangkat, jadi menutup app tidak mengulang dari awal.
class QuestController extends ChangeNotifier {
  QuestController({
    required this.repos,
    required this.profile,
    required this.local,
    this.depth = PersonaDepth.quick,
  });

  final Repositories repos;
  final ProfileController profile;
  final LocalStore local;
  final PersonaDepth depth;

  static const _key = 'quest_progress';

  QuestStep step = QuestStep.greet;
  String nickname = '';
  final interests = <String>[];
  final goals = <String>[];
  final signals = <String, int>{};
  int card = 0;
  int logistics = 0;
  Campus campus = Campus.ganesha;
  ExperienceLevel level = ExperienceLevel.beginner;
  final slots = <Slot>[];
  final formats = <FormatPref>[];
  int duration = 60;
  final open = <String, String>{};

  PersonaQuestions? questions;
  Persona? persona;
  List<Recommendation> recommendations = const [];
  String? error;
  bool _useAi = false;
  bool _disposed = false;

  List<PersonaScenario> get scenarios => questions?.of(depth) ?? const [];

  Future<void> restore() async {
    if (depth == PersonaDepth.deep) {
      step = QuestStep.cards;
    } else {
      final saved = await local.readJson(_key);
      if (saved is Map) _read(saved);
    }
    await loadQuestions();
  }

  Future<void> loadQuestions() async {
    error = null;
    try {
      questions = await repos.persona.questions();
      // Bank pertanyaan bisa berubah versi: kartu tersimpan di luar jangkauan diulang dari awal.
      if (card > scenarios.length) {
        card = 0;
        signals.clear();
      }
    } catch (e) {
      error = errorMessage(e);
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _read(Map saved) {
    step = QuestStep.values.firstWhere(
      (s) => s.name == saved['step'],
      orElse: () => QuestStep.greet,
    );
    // Menutup app saat AI berpikir tidak boleh mengunci di layar tunggu.
    if (step.index > QuestStep.consent.index) step = QuestStep.consent;
    nickname = saved['nickname'] as String? ?? '';
    interests.addAll((saved['interests'] as List? ?? const []).cast<String>());
    goals.addAll((saved['goals'] as List? ?? const []).cast<String>());
    signals.addAll((saved['signals'] as Map? ?? const {}).cast<String, int>());
    card = saved['card'] as int? ?? 0;
  }

  Future<void> _save() => local.writeJson(_key, {
    'step': step.name,
    'nickname': nickname,
    'interests': interests,
    'goals': goals,
    'signals': signals,
    'card': card,
  });

  /// Dipakai "Ulangi Tri Quest" dari Profil.
  static Future<void> clearProgress(LocalStore local) => local.remove(_key);

  void setNickname(String value) {
    nickname = value;
    notifyListeners();
  }

  void pick<T>(void Function() change) {
    change();
    notifyListeners();
  }

  void toggleInterest(String slug) => _toggle(interests, slug, maxInterests);
  void toggleGoal(String slug) => _toggle(goals, slug, maxGoals);

  void _toggle(List<String> list, String value, int max) {
    if (list.contains(value)) {
      list.remove(value);
    } else if (list.length < max) {
      list.add(value);
    }
    notifyListeners();
  }

  bool get canContinue => switch (step) {
    QuestStep.greet => nickname.trim().isNotEmpty,
    QuestStep.bubbles => interests.isNotEmpty,
    QuestStep.logistics => logistics != 2 || slots.isNotEmpty,
    _ => true,
  };

  Future<void> next() async {
    if (_disposed) return;
    if (step == QuestStep.logistics && logistics < logisticsScreens - 1) {
      logistics++;
    } else if (step == QuestStep.logistics) {
      // Profil disimpan sebelum AI dipanggil: kegagalan AI tidak menghalangi masuk app.
      if (!await profile.save(_profile())) {
        error = 'Gagal menyimpan profil, coba lagi.';
        notifyListeners();
        return;
      }
      step = QuestStep.consent;
    } else {
      step = QuestStep.values[step.index + 1];
    }
    error = null;
    await _save();
    notifyListeners();
  }

  /// Satu jawaban kartu skenario; setelah kartu terakhir lanjut ke langkah berikutnya.
  Future<void> answer(String? signal) async {
    if (signal != null) signals[signal] = (signals[signal] ?? 0) + 1;
    card++;
    if (card >= scenarios.length) {
      if (depth == PersonaDepth.deep) {
        step = QuestStep.consent;
        notifyListeners();
        return;
      }
      step = QuestStep.logistics;
    }
    await _save();
    notifyListeners();
  }

  Profile _profile() => Profile(
    interests: List.of(interests),
    goals: List.of(goals),
    experienceLevel: level,
    campus: campus,
    maxDurationMin: duration,
    formatPrefs: List.of(formats),
    slots: List.of(slots),
  );

  /// "Nanti saja" tidak menyentuh consent tersimpan; server hanya memakai AI bila
  /// permintaan ini memintanya (`use_ai`) dan consent ada.
  Future<void> chooseConsent(bool given) async {
    _useAi = given;
    step = QuestStep.thinking;
    error = null;
    notifyListeners();
    if (given) {
      try {
        await repos.persona.setConsent(true);
      } catch (_) {
        // Consent gagal tersimpan: server memakai versi aturan.
      }
    }
    await think();
  }

  Future<void> think() async {
    step = QuestStep.thinking;
    error = null;
    notifyListeners();
    try {
      persona = await repos.persona
          .create(
            version: questions?.version ?? 'v1',
            depth: depth,
            signals: signals,
            open: open,
            useAi: _useAi,
          )
          .timeout(const Duration(seconds: 40));
      recommendations = await repos.recommendations.fetch().catchError(
        (_) => <Recommendation>[],
      );
      step = QuestStep.reveal;
      if (depth == PersonaDepth.quick) await local.remove(_key);
    } on TimeoutException {
      error = 'Tri kelamaan berpikir. Coba lagi sebentar.';
    } catch (e) {
      error = errorMessage(e);
    }
    notifyListeners();
  }

  /// "Pakai di profil": hanya tag yang dicentang pengguna yang digabung.
  Future<bool> applyTags(Iterable<String> tags) async {
    final current = profile.profile;
    if (current == null) return false;
    final merged = {...current.interests, ...tags}.toList();
    return profile.save(
      Profile(
        interests: merged,
        goals: current.goals,
        experienceLevel: current.experienceLevel,
        campus: current.campus,
        maxDurationMin: current.maxDurationMin,
        formatPrefs: current.formatPrefs,
        slots: current.slots,
      ),
    );
  }
}
