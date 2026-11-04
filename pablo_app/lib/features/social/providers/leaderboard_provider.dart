import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';

final leaderboardProvider = FutureProvider.autoDispose<List>((ref) async {
  final response = await ApiClient.dio.get('/leaderboard/global');
  return response.data as List;
});
