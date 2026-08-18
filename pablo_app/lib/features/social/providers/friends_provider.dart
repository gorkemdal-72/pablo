import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';

class FriendsState {
  final List friends;
  final List pendingRequests;
  final bool isLoading;
  
  FriendsState({
    this.friends = const [], 
    this.pendingRequests = const [], 
    this.isLoading = true
  });
  
  FriendsState copyWith({List? friends, List? pendingRequests, bool? isLoading}) {
    return FriendsState(
      friends: friends ?? this.friends,
      pendingRequests: pendingRequests ?? this.pendingRequests,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class FriendsNotifier extends Notifier<FriendsState> {
  @override
  FriendsState build() {
    Future.microtask(() => fetchData());
    return FriendsState();
  }

  Future<void> fetchData() async {
    state = state.copyWith(isLoading: true);
    try {
      // Backend'den hem kabul edilmiş arkadaşları hem de gelen istekleri çekiyoruz
      final friendsRes = await ApiClient.dio.get('/friends');
      final pendingRes = await ApiClient.dio.get('/friends/pending');
      
      state = state.copyWith(
        friends: friendsRes.data as List,
        pendingRequests: pendingRes.data as List,
        isLoading: false
      );
    } catch (e) {
      print("Arkadaş verisi çekilemedi: $e");
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> sendRequest(String username) async {
    try {
      await ApiClient.dio.post('/friends/request', data: {'username': username});
      return true;
    } catch (e) {
      print("İstek gönderme hatası: $e");
      return false; // Kullanıcı yok veya zaten arkadaş
    }
  }

  Future<bool> acceptRequest(String friendshipId) async {
    try {
      await ApiClient.dio.post('/friends/accept/$friendshipId');
      await fetchData(); // Kabul edince listeyi yenile
      return true;
    } catch (e) {
      print("İstek kabul hatası: $e");
      return false;
    }
  }
}

// Tüm uygulamadan erişebilmek için Provider tanımı
final friendsProvider = NotifierProvider<FriendsNotifier, FriendsState>(FriendsNotifier.new);
