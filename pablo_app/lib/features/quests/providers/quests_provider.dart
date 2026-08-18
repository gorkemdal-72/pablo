import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../store/providers/store_provider.dart';

class QuestsState {
  final List availableQuests;
  final List myQuests;
  final bool isLoading;

  QuestsState({
    this.availableQuests = const [], 
    this.myQuests = const [], 
    this.isLoading = true
  });

  QuestsState copyWith({List? availableQuests, List? myQuests, bool? isLoading}) {
    return QuestsState(
      availableQuests: availableQuests ?? this.availableQuests,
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
      final availableRes = await ApiClient.dio.get('/quests/available');
      final myQuestsRes = await ApiClient.dio.get('/quests/my-quests');

      state = state.copyWith(
        availableQuests: availableRes.data as List,
        myQuests: myQuestsRes.data as List,
        isLoading: false
      );
    } catch (e) {
      print("Görevler çekilemedi: $e");
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> assignQuest(String questId) async {
    try {
      await ApiClient.dio.post('/quests/$questId/assign');
      await fetchQuests();
      return true;
    } catch (e) {
      print("Görev atama hatası: $e");
      return false;
    }
  }

  Future<bool> completeQuest(String userQuestId) async {
    try {
      await ApiClient.dio.post('/quests/user-quest/$userQuestId/complete');
      await fetchQuests();
      // Import needed above, but we can just use ref
      ref.read(storeProvider.notifier).fetchStoreData();
      return true;
    } catch (e) {
      print("Görev tamamlama hatası: $e");
      return false;
    }
  }

  Future<void> generateQuests() async {
    try {
      state = state.copyWith(isLoading: true);
      await ApiClient.dio.post('/quests/generate');
      await fetchQuests();
    } catch (e) {
      print("Görev oluşturma hatası: $e");
      state = state.copyWith(isLoading: false);
    }
  }
}

final questsProvider = NotifierProvider<QuestsNotifier, QuestsState>(QuestsNotifier.new);
