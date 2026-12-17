import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/app_clock.dart';
import '../../../core/network/api_client.dart';

class TrackersState {
  final String difficulty;
  final String? nextDifficulty; // yarından itibaren geçerli olacak mod
  final List trackers; // {type, isEnabled, goal, autoGoal, manualGoal, minGoal, maxGoal}
  final bool isLoaded;

  const TrackersState({
    this.difficulty = 'NORMAL',
    this.nextDifficulty,
    // Sunucuya ulaşılamazsa ana ekran boş kalmasın
    this.trackers = const [
      {'type': 'steps', 'isEnabled': true, 'goal': 6000},
      {'type': 'focus', 'isEnabled': true, 'goal': 30},
      {'type': 'sleep', 'isEnabled': true, 'goal': 7},
      {'type': 'screenTime', 'isEnabled': true, 'goal': 5},
    ],
    this.isLoaded = false,
  });

  List get enabled => trackers.where((t) => t['isEnabled'] == true).toList();
  bool isEnabled(String type) => enabled.any((t) => t['type'] == type);
}

class TrackersNotifier extends Notifier<TrackersState> {
  @override
  TrackersState build() => const TrackersState();

  void _apply(dynamic data) {
    state = TrackersState(
      difficulty: data['difficulty'],
      nextDifficulty: data['nextDifficulty'],
      trackers: data['trackers'],
      isLoaded: true,
    );
  }

  // Başarılıysa null, değilse kullanıcıya gösterilecek hata mesajı
  Future<String?> _request(Future<dynamic> Function() send) async {
    try {
      _apply((await send()).data);
      return null;
    } catch (e) {
      return ApiClient.errorMessage(e);
    }
  }

  Future<String?> refresh() =>
      _request(() => ApiClient.dio.get('/tracking/settings', queryParameters: AppClock.query));

  Future<String?> setEnabled(String type, bool isEnabled) =>
      _request(() => ApiClient.dio.put('/tracking/settings/$type', data: {'isEnabled': isEnabled}));

  // goal null ise otomatik hedefe döner
  Future<String?> setGoal(String type, num? goal) =>
      _request(() => ApiClient.dio.put('/tracking/settings/$type', data: {'dailyGoal': goal}));

  Future<String?> setDifficulty(String difficulty) =>
      _request(() => ApiClient.dio.put('/tracking/difficulty', data: {'difficulty': difficulty}));
}

final trackersProvider = NotifierProvider<TrackersNotifier, TrackersState>(TrackersNotifier.new);
