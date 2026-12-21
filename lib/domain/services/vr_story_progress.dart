import 'dart:convert';

import '../../utils/constants/vr_games_constants.dart';
import '../models/vr_game_save_entry.dart';
import 'vr_game_save_store.dart';

/// A linear episode. Persist stable IDs, never translated copy or array indices.
/// Append new beats freely. Use a new story ID for an incompatible rewrite.
final class VrStory {
  VrStory({
    required this.id,
    required this.title,
    required Map<String, String> objectives,
    required this.ending,
  }) : objectives = Map.unmodifiable(objectives) {
    if (!_validId(id) ||
        title.trim().isEmpty ||
        ending.trim().isEmpty ||
        objectives.isEmpty ||
        objectives.length > 256 ||
        objectives.entries.any(
          (e) => !_validId(e.key) || e.value.trim().isEmpty,
        )) {
      throw ArgumentError(
        'Expected a named story with ordered, named objectives.',
      );
    }
  }

  static bool _validId(String id) =>
      id.length <= 64 && RegExp(r'^[a-zA-Z0-9_.-]+$').hasMatch(id);

  final String id;
  final String title;
  final Map<String, String> objectives;
  final String ending;
}

/// One live session per story and profile. Host storage stays in the existing
/// [VrGameSaveStore] format. Mutations only write at checkpoints, never per eye.
/// Persist the store from [onSaved] and restore it before opening the session.
final class VrStoryProgress {
  VrStoryProgress({
    required this.story,
    required VrGameSaveStore store,
    String scope = 'local',
    this.onSaved,
  }) : _store = store,
       _key = 'story.v1:${story.id}:$scope' {
    if (!VrStory._validId(scope) ||
        _key.length > VrGamesConstants.maxGameIdLength) {
      throw ArgumentError.value(scope, 'scope');
    }
    final saved = store.loadEntry(_key);
    if (saved == null) return;
    try {
      final data = jsonDecode(utf8.decode(saved.stateBytes));
      if (data is! Map || data['version'] != 1) return;
      final done = data['done'];
      if (done is! List || done.length > story.objectives.length) return;
      var count = 0;
      for (final id in story.objectives.keys.take(done.length)) {
        if (done[count++] != id) return;
      }
      _step = count;
      final time = data['bestTimeMs'];
      if (completed && time is int && time > 0) _bestTimeMs = time;
    } on FormatException {
      // One damaged checkpoint must not prevent opening other games.
    }
  }

  final VrStory story;
  final VrGameSaveStore _store;
  final String _key;
  final void Function()? onSaved;
  int _step = 0;
  int? _bestTimeMs;

  int get step => _step;
  int? get bestTimeMs => _bestTimeMs;
  bool get completed => step == story.objectives.length;
  String? get nextId =>
      completed ? null : story.objectives.keys.elementAt(step);
  String get message => story.objectives[nextId] ?? story.ending;

  /// Out-of-order and repeated events (including held buttons) are no-ops.
  bool advance(String id) {
    if (id != nextId) return false;
    _save(step + 1, null);
    return true;
  }

  /// Only a completed episode may receive a personal best. The game validates
  /// each subsequent run (e.g. intact cargo) before calling this method.
  bool recordTime(int milliseconds) {
    if (!completed ||
        milliseconds <= 0 ||
        (_bestTimeMs != null && milliseconds >= _bestTimeMs!)) {
      return false;
    }
    _save(step, milliseconds);
    return true;
  }

  void _save(int nextStep, int? time) {
    final bytes = utf8.encode(
      jsonEncode({
        'version': 1,
        'done': story.objectives.keys.take(nextStep).toList(),
        if (time != null) 'bestTimeMs': time,
      }),
    );
    _store.saveEntry(
      VrGameSaveEntry(
        gameId: _key,
        stateBytes: bytes,
        updatedAtIso: DateTime.now().toUtc().toIso8601String(),
      ),
    );
    _step = nextStep;
    _bestTimeMs = time;
    onSaved?.call();
  }
}
