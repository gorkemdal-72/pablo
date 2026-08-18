import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';

class StoreState {
  final List items;
  final List inventory;
  final int coinBalance;
  final num totalXp;
  final int level;
  final bool isLoading;

  StoreState({
    this.items = const [],
    this.inventory = const [],
    this.coinBalance = 0,
    this.totalXp = 0,
    this.level = 1,
    this.isLoading = true,
  });

  StoreState copyWith({
    List? items, 
    List? inventory, 
    int? coinBalance, 
    num? totalXp,
    int? level,
    bool? isLoading
  }) {
    return StoreState(
      items: items ?? this.items,
      inventory: inventory ?? this.inventory,
      coinBalance: coinBalance ?? this.coinBalance,
      totalXp: totalXp ?? this.totalXp,
      level: level ?? this.level,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class StoreNotifier extends Notifier<StoreState> {
  @override
  StoreState build() {
    Future.microtask(() => fetchStoreData());
    return StoreState();
  }

  Future<void> fetchStoreData() async {
    state = state.copyWith(isLoading: true);
    try {
      final itemsRes = await ApiClient.dio.get('/store/items');
      final invRes = await ApiClient.dio.get('/store/inventory');

      state = state.copyWith(
        items: itemsRes.data as List,
        inventory: invRes.data['inventory'] as List,
        coinBalance: invRes.data['coinBalance'] as int,
        totalXp: invRes.data['totalXp'] as num,
        level: invRes.data['level'] as int,
        isLoading: false,
      );
    } catch (e) {
      print("Mağaza verisi çekilemedi: $e");
      state = state.copyWith(isLoading: false);
    }
  }

  Future<bool> buyItem(String itemId) async {
    try {
      await ApiClient.dio.post('/store/buy/$itemId');
      await fetchStoreData(); // Yenile
      return true;
    } catch (e) {
      print("Satın alma hatası: $e");
      return false;
    }
  }

  Future<bool> equipItem(String itemId) async {
    try {
      await ApiClient.dio.post('/store/equip/$itemId');
      await fetchStoreData(); // Yenile
      return true;
    } catch (e) {
      print("Kuşanma hatası: $e");
      return false;
    }
  }
}

final storeProvider = NotifierProvider<StoreNotifier, StoreState>(StoreNotifier.new);
