import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pablo_app/features/character/presentation/pablo_avatar.dart';

// Her vücut, ruh hali ve eşya kombinasyonu hatasız çizilmeli (sprite tanımındaki bir yazım hatası burada patlar)
void main() {
  testWidgets('PabloAvatar tüm kombinasyonları çizer', (tester) async {
    List item(String key) => [{'item': {'assetUrl': 'pixel:$key'}}];
    final items = <List>[[], item('crown'), item('pirate'), item('bandana'), item('nerd'), item('matrix'), [{'item': {'assetUrl': null}}]];

    for (final lvl in [0, 1, 2, 3, 5]) {
      for (final mood in ['happy', 'neutral', 'tired', 'strained', 'bored', 'sick', 'unknown', null]) {
        for (final equipped in items) {
          await tester.pumpWidget(MaterialApp(
            home: PabloAvatar(legsLevel: lvl, mood: mood, equippedItems: equipped),
          ));
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
}
