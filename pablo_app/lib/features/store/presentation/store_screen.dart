import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/store_provider.dart';

class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    final storeState = ref.watch(storeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pablo Mağaza'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Center(
              child: Text(
                '🪙 ${storeState.coinBalance}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.amber),
              ),
            ),
          )
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Mağaza (Satın Al)', icon: Icon(Icons.storefront)),
            Tab(text: 'Çantam (Kuşan)', icon: Icon(Icons.backpack)),
          ],
        ),
      ),
      body: storeState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildStoreTab(storeState, ref),
                _buildInventoryTab(storeState, ref),
              ],
            ),
    );
  }

  Widget _buildStoreTab(StoreState state, WidgetRef ref) {
    if (state.items.isEmpty) return const Center(child: Text('Mağaza şu an boş.'));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: state.items.length,
      itemBuilder: (context, index) {
        final item = state.items[index];
        final isOwned = state.inventory.any((inv) => inv['itemId'] == item['id']);

        return Card(
          child: ListTile(
            leading: _getCategoryIcon(item['category']),
            title: Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${item['description']}'),
            trailing: isOwned
                ? const Text('Sende Var', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))
                : ElevatedButton(
                    onPressed: () async {
                      if (state.coinBalance >= item['price']) {
                        final messenger = ScaffoldMessenger.of(context);
                        final success = await ref.read(storeProvider.notifier).buyItem(item['id']);
                        if (success && mounted) {
                          messenger.showSnackBar(const SnackBar(content: Text('Satın alındı!')));
                        }
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yetersiz Coin!')));
                      }
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.amber, foregroundColor: Colors.black),
                    child: Text('🪙 ${item['price']}'),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildInventoryTab(StoreState state, WidgetRef ref) {
    if (state.inventory.isEmpty) return const Center(child: Text('Çantanız tamamen boş. Mağazadan bir şeyler alın!'));

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: state.inventory.length,
      itemBuilder: (context, index) {
        final inv = state.inventory[index];
        final item = inv['item'];
        final isEquipped = inv['isEquipped'];

        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Card(
          color: isEquipped 
              ? (isDark ? Colors.blue.withOpacity(0.15) : Colors.blue.shade50)
              : Theme.of(context).cardColor,
          child: ListTile(
            leading: _getCategoryIcon(item['category']),
            title: Text(item['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(item['category'].toUpperCase()),
            trailing: OutlinedButton(
              onPressed: () {
                ref.read(storeProvider.notifier).equipItem(item['id']);
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: isEquipped ? Colors.white : Colors.blue,
                backgroundColor: isEquipped ? Colors.blue : Colors.transparent
              ),
              child: Text(isEquipped ? 'Çıkart' : 'Kuşan'),
            ),
          ),
        );
      },
    );
  }

  Icon _getCategoryIcon(String category) {
    switch (category) {
      case 'hat': return const Icon(Icons.face, color: Colors.blue);
      case 'glasses': return const Icon(Icons.remove_red_eye, color: Colors.orange);
      case 'title': return const Icon(Icons.badge, color: Colors.purple);
      default: return const Icon(Icons.shopping_bag);
    }
  }
}
