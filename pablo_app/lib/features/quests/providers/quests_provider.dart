import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/app_clock.dart';
import '../../../core/network/api_client.dart';
import '../../store/providers/store_provider.dart';

class QuestsState {
  final List myQuests;
  final bool isLoading;

  QuestsState({
    this.myQuests = const [],
    this.isLoading = true
  });

  QuestsState copyWith({List? myQuests, bool? isLoading}) {
    return QuestsState(
      myQuests: myQuests ?? this.myQuests,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class QuestsNotifier extends Notifier<QuestsState> {
  @override
  QuestsState build() {
    Future.microtask(() => fetchQuests());
    return QuestsState();
  }

  Future<void> fetchQuests() async {
    state = state.copyWith(isLoading: true);
    try {
      final myQuestsRes = await ApiClient.dio.get('/quests/my-quests', queryParameters: AppClock.query);

      state = state.copyWith(
        myQuests: myQuestsRes.data as List,
        isLoading: false
      );
    } catch (e) {
      print("Görevler çekilemedi: $e");
      state = state.copyWith(isLoading: false);
    }
  }

  // Kullanıcıya gösterilecek sonuç mesajını döndürür
  Future<String> completeQuest(String userQuestId) async {
    try {
      final res = await ApiClient.dio.post('/quests/user-quest/$userQuestId/complete', queryParameters: AppClock.query);
      await fetchQuests();
      ref.read(storeProvider.notifier).fetchStoreData();

      final reward = res.data['quest']['rewardItem'];
      return 'Tebrikler! +${res.data['coinReward']} Coin ve +${res.data['xpReward']} XP kazandın!'
          '${reward != null ? ' "${reward['name']}" da senin!' : ''}'
          '${res.data['sick'] == true ? ' (Pablo hasta olduğu için ödül yarıya indi)' : ''}';
    } catch (e) {
      return ApiClient.errorMessage(e);
    }
  }
}

final questsProvider = NotifierProvider<QuestsNotifier, QuestsState>(QuestsNotifier.new);
