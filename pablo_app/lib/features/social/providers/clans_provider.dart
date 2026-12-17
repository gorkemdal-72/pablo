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

  Future<List> searchClans(String search) async {
    final response = await ApiClient.dio.get('/clans', queryParameters: {
      if (search.isNotEmpty) 'search': search,
    });
    return response.data as List;
  }

  // Aşağıdakiler başarılıysa null, değilse kullanıcıya gösterilecek hata mesajını döndürür
  Future<String?> createClan(String name, String description) async {
    return _run(() => ApiClient.dio.post('/clans/create', data: {
      'name': name,
      if (description.isNotEmpty) 'description': description,
    }));
  }

  Future<String?> joinClan(String clanId) async {
    return _run(() => ApiClient.dio.post('/clans/join/$clanId'));
  }

  Future<String?> leaveClan() async {
    return _run(() => ApiClient.dio.post('/clans/leave'));
  }

  Future<String?> _run(Future<void> Function() action) async {
    try {
      await action();
      await fetchMyClan();
      return null;
    } catch (e) {
      print("Klan işlemi hatası: $e");
      return ApiClient.errorMessage(e);
    }
  }
}

final clanProvider = NotifierProvider<ClanNotifier, ClanState>(ClanNotifier.new);
