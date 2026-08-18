import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';

class ClanState {
  final Map<String, dynamic>? clan;
  final bool isLoading;
  
  ClanState({this.clan, this.isLoading = true});
  
  ClanState copyWith({Map<String, dynamic>? clan, bool? isLoading, bool clearClan = false}) {
    return ClanState(
      clan: clearClan ? null : (clan ?? this.clan),
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class ClanNotifier extends Notifier<ClanState> {
  @override
  ClanState build() {
    Future.microtask(() => fetchMyClan());
    return ClanState();
  }

  Future<void> fetchMyClan() async {
    state = state.copyWith(isLoading: true);
    try {
      final response = await ApiClient.dio.get('/clans/my-clan');
      if (response.data != null && response.data != '') {
        state = state.copyWith(clan: response.data, isLoading: false);
      } else {
        state = state.copyWith(clearClan: true, isLoading: false);
      }
    } catch (e) {
      print("Klan verisi çekilemedi: $e");
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> createClan(String name, String description) async {
    try {
      await ApiClient.dio.post('/clans', data: {
        'name': name,
        'description': description
      });
      await fetchMyClan();
      return true;
    } catch (e) {
      print("Klan oluşturma hatası: $e");
      return false;
    }
  }

  Future<bool> joinClan(String clanId) async {
    try {
      await ApiClient.dio.post('/clans/$clanId/join');
      await fetchMyClan();
      return true;
    } catch (e) {
      print("Klana katılma hatası: $e");
      return false;
    }
  }
}

final clanProvider = NotifierProvider<ClanNotifier, ClanState>(ClanNotifier.new);
