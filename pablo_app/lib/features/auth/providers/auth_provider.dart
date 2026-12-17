import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'dart:async';
import '../../../core/network/api_client.dart';
import '../../../data/secure_storage.dart';
import '../../quests/providers/quests_provider.dart';
import '../../social/providers/clans_provider.dart';
import '../../social/providers/friends_provider.dart';
import '../../store/providers/store_provider.dart';
import '../../trackers/providers/trackers_provider.dart';

class AuthNotifier extends AsyncNotifier<bool> {
  @override
  FutureOr<bool> build() async {
    // Uygulama açıldığında cihazda kayıtlı token var mı kontrol et
    final token = await SecureStorage.getToken();
    return token != null;
  }

  Future<void> login(String email, String password) async {
    state = const AsyncValue.loading();
    try {
      final response = await ApiClient.dio.post('/auth/login', data: {
        'email': email,
        'password': password,
      });
      
      final token = response.data['access_token'];
      if (token == null) {
        state = AsyncValue.error('Sunucudan token alınamadı.', StackTrace.current);
        return;
      }
      await _startSession(token);
    } on DioException catch (e) {
      state = AsyncValue.error(
        e.response?.data['message'] ?? 'Giriş yapılırken bir hata oluştu.',
        StackTrace.current,
      );
    } catch (e) {
      state = AsyncValue.error('Beklenmeyen hata: $e', StackTrace.current);
    }
  }

  Future<void> register(String username, String email, String password) async {
    state = const AsyncValue.loading();
    try {
      final response = await ApiClient.dio.post('/auth/register', data: {
        'username': username,
        'email': email,
        'password': password,
      });
      
      final token = response.data['access_token'];
      if (token == null) {
        state = AsyncValue.error('Sunucudan token alınamadı.', StackTrace.current);
        return;
      }
      await _startSession(token);
    } on DioException catch (e) {
      String errorMsg = 'Kayıt olunamadı.';
      if (e.response?.data['message'] is List) {
        errorMsg = (e.response?.data['message'] as List).join('\n');
      } else if (e.response?.data['message'] != null) {
        errorMsg = e.response?.data['message'];
      }
      state = AsyncValue.error(errorMsg, StackTrace.current);
    } catch (e) {
      state = AsyncValue.error('Beklenmeyen hata: $e', StackTrace.current);
    }
  }

  // Önceki hesabın klan, görev vb. verisi yeni hesapta görünmesin diye hepsi yeni token ile yeniden yüklenir
  Future<void> _startSession(String token) async {
    await SecureStorage.saveToken(token);
    for (final p in [clanProvider, friendsProvider, questsProvider, storeProvider, trackersProvider]) {
      ref.invalidate(p);
    }
    state = const AsyncValue.data(true);
  }

  Future<void> logout() async {
    state = const AsyncValue.loading();
    await SecureStorage.deleteToken();
    state = const AsyncValue.data(false);
  }
}

// Riverpod Provider tanımı
final authProvider = AsyncNotifierProvider<AuthNotifier, bool>(() {
  return AuthNotifier();
});
