import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pablo_app/core/network/api_client.dart';
import 'package:pablo_app/features/home/presentation/home_screen.dart';
import 'package:pablo_app/features/quests/presentation/quests_screen.dart';
import 'package:pablo_app/features/trackers/presentation/tracker_settings_screen.dart';
import 'package:pablo_app/features/trackers/tracker_info.dart';

class _FakeApi implements HttpClientAdapter {
  final requests = <String>[];

  static const _goals = {'steps': 12250, 'focus': 35, 'sleep': 7.75, 'screenTime': 4.5, 'exercise': 20, 'water': 9};

  dynamic _body(String path) => switch (path) {
        '/tracking/settings' || '/tracking/settings/water' || '/tracking/difficulty' => {
            'difficulty': 'NORMAL',
            'nextDifficulty': 'HARD',
            'isSick': false,
            'trackers': [
              for (final e in _goals.entries)
                {'type': e.key, 'isEnabled': true, 'goal': e.value, 'autoGoal': e.value, 'manualGoal': null, 'minGoal': 1, 'maxGoal': 15000},
            ],
          },
        '/tracking/entries/today' => [
            {'type': 'steps', 'value': 10432, 'source': 'sensor', 'xp': 120.5},
            {'type': 'water', 'value': 3, 'source': 'manual', 'xp': 75},
          ],
        '/tracking/profile' => {
            'stats': [{'statType': 'legs', 'level': 3}],
            'mood': {'code': 'sick', 'message': 'Hastalandım... Bugün bir hedefini tuttur, yarın iyileşirim. (Görev ödülleri yarıya indi)'},
          },
        '/quests/my-quests' => [
            {
              'id': 'a', 'status': 'ACTIVE', 'endDate': '2026-11-25T20:59:59.999Z', 'progress': {'value': 1, 'target': 3, 'done': false},
              'quest': {'title': 'Seri: Adım', 'description': '3 gün üst üste 5000 adım at.', 'type': 'STREAK', 'trackingType': 'steps', 'coinReward': 60, 'xpReward': 300, 'rewardItem': null},
            },
            {
              'id': 'b', 'status': 'READY', 'endDate': '2026-11-23T20:59:59.999Z', 'progress': null,
              'quest': {'title': 'Denge Günü', 'description': 'En az 3 takip.', 'type': 'BALANCE', 'trackingType': null, 'coinReward': 20, 'xpReward': 100, 'rewardItem': null},
            },
          ],
        '/store/inventory' => {'coinBalance': 10, 'totalXp': 100, 'level': 1, 'inventory': []},
        _ => [],
      };

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add('${options.method} ${options.path} ${options.data ?? ''}');
    return ResponseBody.fromString(jsonEncode(_body(options.path)), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _FakeApi api;
  setUp(() => ApiClient.dio.httpClientAdapter = api = _FakeApi());

  Future<void> pump(WidgetTester tester, Widget screen) async {
    // Küçük bir telefon: taşma olursa test patlar
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(child: MaterialApp(home: screen)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('ana ekran 6 takiple taşmaz, su kartı bir bardak ekler', (tester) async {
    await pump(tester, const HomeScreen());
    expect(find.text('Zindelik'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('/ 9'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('/ 12250'), findsOneWidget);

    await tester.ensureVisible(find.text('/ 9'));
    await tester.pump();
    await tester.tap(find.text('/ 9'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.requests.where((r) => r.startsWith('POST /tracking/entry') && r.contains('water') && r.contains('value: 4')), hasLength(1));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('takip ayarları taşmaz ve değişikliği gönderir', (tester) async {
    await pump(tester, const TrackerSettingsScreen());
    expect(find.textContaining('Yarından itibaren'), findsOneWidget);

    await tester.tap(find.text('Kolay'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.requests, contains('PUT /tracking/difficulty {difficulty: EASY}'));

    await tester.scrollUntilVisible(find.text('Su'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byType(Switch).last);
    await tester.pump(const Duration(milliseconds: 100));
    expect(api.requests, contains('PUT /tracking/settings/water {isEnabled: false}'));
  });

  testWidgets('hedef penceresi açılıp kapanır', (tester) async {
    await pump(tester, const TrackerSettingsScreen());
    await tester.tap(find.byTooltip('Adım hedefini değiştir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '8000');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(api.requests, contains('PUT /tracking/settings/steps {dailyGoal: 8000}'));
  });

  testWidgets('görev ekranı yeni türleri ve ilerlemeyi gösterir', (tester) async {
    await pump(tester, const QuestsScreen());
    expect(find.text('Seri'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(find.text('Ödülü Al'), findsOneWidget);
  });

  test('formatAmount', () {
    expect([7.0, 7.25, 7.5, 10, 6500, 0].map(formatAmount), ['7', '7.25', '7.5', '10', '6500', '0']);
  });
}
