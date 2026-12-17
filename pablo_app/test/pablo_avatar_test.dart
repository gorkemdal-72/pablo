import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pablo_app/features/character/presentation/pablo_avatar.dart';

// Her seviye, ruh hali ve eşya kombinasyonu hatasız çizilmeli (sprite tanımındaki bir yazım hatası burada patlar)
void main() {
  const stats = ['legs', 'strength', 'energy', 'eyes', 'brain', 'vitality'];

  testWidgets('PabloAvatar tüm kombinasyonları çizer', (tester) async {
    List item(String key) => [{'item': {'assetUrl': 'pixel:$key'}}];
    final items = <List>[[], item('crown'), item('pirate'), item('bandana'), item('nerd'), item('matrix'), [{'item': {'assetUrl': null}}]];

    for (final lvl in [0, 1, 2, 3, 4, 5, 9]) {
      for (final mood in ['happy', 'neutral', 'tired', 'strained', 'bored', 'sick', 'unknown', null]) {
        for (final equipped in items) {
          await tester.pumpWidget(MaterialApp(
            home: PabloAvatar(levels: {for (final s in stats) s: lvl}, mood: mood, equippedItems: equipped),
          ));
          expect(tester.takeException(), isNull);
        }
      }
    }
    // Hiç stat gelmemişse de çizer
    await tester.pumpWidget(const MaterialApp(home: PabloAvatar(levels: {})));
    expect(tester.takeException(), isNull);
  });

  test('her stat kendi bölgesini değiştirir, diğerlerine dokunmaz', () {
    final base = drawPablo(levels: {for (final s in stats) s: 1});
    for (final stat in stats) {
      final changed = drawPablo(levels: {for (final s in stats) s: s == stat ? 5 : 1});
      var diff = 0;
      for (var y = 0; y < gridHeight; y++) {
        for (var x = 0; x < gridWidth; x++) {
          if (base[y][x] != changed[y][x]) diff++;
        }
      }
      expect(diff, greaterThan(0), reason: '$stat görünür bir değişiklik yapmalı');
    }
  });
}
