import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vrlizate_games/vrlizate_games.dart';

void main() {
  VrStory story([Map<String, String>? objectives]) => VrStory(
    id: 'light',
    title: 'Light',
    objectives: objectives ?? {'clean': 'Clean', 'play': 'Play'},
    ending: 'Victory',
  );

  test('only ordered transitions save, including after a cold restart', () {
    final store = VrGameSaveStore();
    var writes = 0;
    final run = VrStoryProgress(
      story: story(),
      store: store,
      onSaved: () => writes++,
    );
    expect(run.message, 'Clean');
    expect(run.advance('play'), isFalse);
    expect(run.advance('clean'), isTrue);
    expect(run.advance('clean'), isFalse);
    expect(run.recordTime(1), isFalse);
    expect(writes, 1);
    final disk = VrGameSaveStore()..restoreFromJsonString(store.toJsonString());
    final resumed = VrStoryProgress(story: story(), store: disk);
    expect(resumed.message, 'Play');
    expect(resumed.advance('play'), isTrue);
    expect(resumed.completed, isTrue);
    expect(resumed.message, 'Victory');
    expect(resumed.advance('play'), isFalse);
    expect(resumed.recordTime(0), isFalse);
    expect(resumed.recordTime(8300), isTrue);
    expect(resumed.recordTime(8400), isFalse);
    expect(resumed.recordTime(8100), isTrue);
    expect(VrStoryProgress(story: story(), store: disk).bestTimeMs, 8100);
    expect(
      VrStoryProgress(story: story(), store: disk, scope: 'guest').step,
      0,
    );
    expect(
      VrStoryProgress(
        story: story({'clean': 'Limpia', 'play': 'Toca', 'go': 'Go'}),
        store: disk,
      ).nextId,
      'go',
    );
    expect(
      VrStoryProgress(
        story: story({'play': 'Play', 'clean': 'Clean'}),
        store: disk,
      ).step,
      0,
    );
  });
  test('corrupt payload and invalid identifiers never award victory', () {
    final store = VrGameSaveStore()..recordHighScore('light', 12);
    for (final damaged in [
      '{',
      '[]',
      '{"version":1,"done":["clean","clean"]}',
      '{"version":2,"done":["clean","play"]}',
    ]) {
      store.saveEntry(
        VrGameSaveEntry(
          gameId: 'story.v1:light:local',
          stateBytes: utf8.encode(damaged),
        ),
      );
      expect(VrStoryProgress(story: story(), store: store).step, 0);
    }
    expect(store.highScoreFor('light'), 12);
    expect(() => story({}), throwsArgumentError);
    expect(() => story({'a:b': 'Play'}), throwsArgumentError);
    expect(
      () => VrStoryProgress(story: story(), store: store, scope: 'a:b'),
      throwsArgumentError,
    );
  });
}
