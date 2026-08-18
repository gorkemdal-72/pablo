import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/friends_provider.dart';
import '../providers/clans_provider.dart';

class SocialScreen extends ConsumerStatefulWidget {
  const SocialScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends ConsumerState<SocialScreen> {
  final TextEditingController _friendSearchController = TextEditingController();

  @override
  void dispose() {
    _friendSearchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sosyal Ağ'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Arkadaşlar'),
              Tab(text: 'Klanım'),
              Tab(text: 'Sıralama'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildFriendsTab(),
            _buildClanTab(),
            _buildLeaderboardTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendsTab() {
    final friendsState = ref.watch(friendsProvider);

    if (friendsState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(friendsProvider.notifier).fetchData(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // --- Arkadaş Ekleme Bölümü ---
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _friendSearchController,
                  decoration: InputDecoration(
                    hintText: 'Kullanıcı adı ile ara...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: () async {
                  final username = _friendSearchController.text.trim();
                  if (username.isNotEmpty) {
                    final success = await ref.read(friendsProvider.notifier).sendRequest(username);
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(success ? 'İstek Gönderildi!' : 'Kullanıcı bulunamadı veya istek zaten var.')),
                      );
                    }
                    if (success) _friendSearchController.clear();
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('Ekle'),
              )
            ],
          ),
          const SizedBox(height: 24),
          
          // --- Gelen İstekler ---
          if (friendsState.pendingRequests.isNotEmpty) ...[
            const Text('Gelen İstekler', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.deepPurpleAccent)),
            const SizedBox(height: 8),
            ...friendsState.pendingRequests.map((req) {
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(req['user']['username'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  trailing: IconButton(
                    icon: const Icon(Icons.check_circle, color: Colors.green, size: 32),
                    onPressed: () {
                      ref.read(friendsProvider.notifier).acceptRequest(req['id']);
                    },
                  ),
                ),
              );
            }).toList(),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 16),
          ],
          
          // --- Arkadaşlar Listesi ---
          const Text('Arkadaşlarım', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (friendsState.friends.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Text('Henüz arkadaşınız yok. Yukarıdan birilerini eklemeye başlayın!', style: TextStyle(color: Colors.grey)),
            ),
          ...friendsState.friends.map((friend) {
            return Card(
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.deepPurple.withOpacity(0.2),
                  child: const Icon(Icons.person, color: Colors.deepPurpleAccent),
                ),
                title: Text(friend['username']),
                trailing: const Icon(Icons.directions_run, color: Colors.grey),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildClanTab() {
    return const Center(child: Text('Klan bilgileri ve klan üyeleri burada listelenecek.'));
  }

  Widget _buildLeaderboardTab() {
    return const Center(child: Text('En yüksek seviyeli oyuncular (Top 100) burada yer alacak.'));
  }
}


