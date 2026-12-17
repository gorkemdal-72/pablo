import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/friends_provider.dart';
import '../providers/clans_provider.dart';
import '../providers/leaderboard_provider.dart';
import '../../profile/presentation/profile_screen.dart';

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
                onTap: () => _openProfile(friend['id']),
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  void _openProfile(String userId) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileScreen(userId: userId)));
  }

  Widget _buildClanTab() {
    final clanState = ref.watch(clanProvider);

    if (clanState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (clanState.clan == null) {
      return const _ClanFinder();
    }

    final clan = clanState.clan!;
    final members = clan['members'] as List;

    return RefreshIndicator(
      onRefresh: () => ref.read(clanProvider.notifier).fetchMyClan(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(clan['name'], style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          if (clan['description'] != null) ...[
            const SizedBox(height: 4),
            Text(clan['description'], style: const TextStyle(color: Colors.grey)),
          ],
          const SizedBox(height: 16),
          Text('Üyeler (${members.length}/50)', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          ...members.map((m) {
            return Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(m['user']['username']),
                trailing: m['role'] == 'ADMIN' ? const Icon(Icons.shield, color: Colors.amber) : null,
                onTap: () => _openProfile(m['user']['id']),
              ),
            );
          }),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            label: const Text('Klandan Ayrıl', style: TextStyle(color: Colors.redAccent)),
            onPressed: () => _confirmLeave(members.length == 1),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLeave(bool isLastMember) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Klandan ayrılıyor musun?'),
        content: Text(isLastMember
            ? 'Son üye sensin, ayrılırsan klan silinir.'
            : 'İstediğin zaman başka bir klana katılabilirsin.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ayrıl')),
        ],
      ),
    );
    if (confirmed != true) return;

    final error = await ref.read(clanProvider.notifier).leaveClan();
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Widget _buildLeaderboardTab() {
    final leaderboard = ref.watch(leaderboardProvider);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(leaderboardProvider.future),
      child: leaderboard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => ListView(
          padding: const EdgeInsets.all(32),
          children: const [Text('Sıralama yüklenemedi. Yenilemek için aşağı çek.', textAlign: TextAlign.center)],
        ),
        data: (rows) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Bu Haftanın En Çok Yürüyenleri', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            const Text('Sadece telefondan otomatik alınan adımlar sayılır. Her pazartesi sıfırlanır.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text('Bu hafta henüz kimse adım kaydetmedi.', style: TextStyle(color: Colors.grey)),
              ),
            ...rows.map((row) {
              final isMe = row['isMe'] == true;
              return Card(
                color: isMe ? Colors.deepPurple.withOpacity(0.15) : null,
                child: ListTile(
                  leading: CircleAvatar(child: Text('${row['rank']}')),
                  title: Text(row['username'] ?? '', style: TextStyle(fontWeight: isMe ? FontWeight.bold : FontWeight.normal)),
                  subtitle: Text('Lv.${row['level']}'),
                  trailing: Text('${(row['weeklySteps'] as num).toInt()} adım', style: const TextStyle(fontWeight: FontWeight.bold)),
                  onTap: isMe ? null : () => _openProfile(row['userId']),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// Henüz klanı olmayan kullanıcı için: klan ara, katıl veya yeni klan kur
class _ClanFinder extends ConsumerStatefulWidget {
  const _ClanFinder();

  @override
  ConsumerState<_ClanFinder> createState() => _ClanFinderState();
}

class _ClanFinderState extends ConsumerState<_ClanFinder> {
  final TextEditingController _searchController = TextEditingController();
  List _clans = [];
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });
    try {
      final clans = await ref.read(clanProvider.notifier).searchClans(_searchController.text.trim());
      if (mounted) setState(() => _clans = clans);
    } catch (e) {
      print("Klan arama hatası: $e");
      if (mounted) setState(() => _hasError = true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showError(String error) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _join(String clanId) async {
    final error = await ref.read(clanProvider.notifier).joinClan(clanId);
    if (error != null) _showError(error);
  }

  void _showCreateDialog() {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yeni Klan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              maxLength: 30,
              decoration: const InputDecoration(labelText: 'Klan adı'),
            ),
            TextField(
              controller: descriptionController,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () async {
              final navigator = Navigator.of(context);
              final error = await ref.read(clanProvider.notifier).createClan(
                nameController.text.trim(),
                descriptionController.text.trim(),
              );
              if (error != null) {
                _showError(error);
                return;
              }
              navigator.pop();
            },
            child: const Text('Kur'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _search,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ElevatedButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Yeni Klan Kur'),
            onPressed: _showCreateDialog,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Klan adı ile ara...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              suffixIcon: IconButton(
                icon: const Icon(Icons.search),
                tooltip: 'Ara',
                onPressed: _search,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_hasError)
            const Text('Klanlar yüklenemedi. Yenilemek için aşağı çek.', style: TextStyle(color: Colors.grey))
          else if (_clans.isEmpty)
            const Text('Klan bulunamadı. İlk klanı sen kurabilirsin!', style: TextStyle(color: Colors.grey))
          else
            ..._clans.map((clan) {
              final memberCount = clan['_count']['members'] as int;
              return Card(
                child: ListTile(
                  title: Text(clan['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(clan['description'] ?? '$memberCount/50 üye'),
                  trailing: ElevatedButton(
                    onPressed: memberCount >= 50 ? null : () => _join(clan['id']),
                    child: Text(memberCount >= 50 ? 'Dolu' : 'Katıl'),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}


