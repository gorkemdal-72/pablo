import 'package:dio/dio.dart';
import '../../data/secure_storage.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  // Gerçek telefon için: flutter run --dart-define=API_URL=http://<bilgisayarın-ip'si>:3000
  // Verilmezse Android emülatör için 10.0.2.2, iOS/Web için localhost kullanılır.
  static const String _apiUrl = String.fromEnvironment('API_URL');
  static final String _baseUrl = _apiUrl.isNotEmpty
      ? _apiUrl
      : defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:3000'
          : 'http://localhost:3000';

  static final Dio dio = Dio(BaseOptions(
    baseUrl: _baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
    headers: {
      'Content-Type': 'application/json',
    },
  ));

  // Sunucunun hata mesajını kullanıcıya gösterilecek metne çevirir
  static String errorMessage(Object e) {
    final data = e is DioException ? e.response?.data : null;
    final msg = data is Map ? data['message'] : null;
    if (msg is List) return msg.join('\n');
    return msg?.toString() ?? 'İşlem başarısız, bağlantını kontrol et.';
  }

  static void initialize() {
    // Her istek atılmadan önce araya girip (intercept) varsa JWT token'ı Header'a ekler
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await SecureStorage.getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          return handler.next(options);
        },
      ),
    );
  }
}
