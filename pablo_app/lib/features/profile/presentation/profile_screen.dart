import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../store/providers/store_provider.dart';
import 'settings_screen.dart';
import '../../character/presentation/pablo_avatar.dart';
import '../../trackers/tracker_info.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  // null ise kullanıcının kendi profili
  final String? userId;

  const ProfileScreen({super.key, this.userId});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _user;
  List _stats = [];
  List _badges = [];
  List _personalBests = [];
  List _inventory = [];
  String? _privateMessage;
  Map? _mood;

  bool get _isOwn => widget.userId == null;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    try {
      final res = await ApiClient.dio.get('/tracking/profile', queryParameters: {
        if (widget.userId != null) 'userId': widget.userId,
      });
      if (mounted) {
        setState(() {
          _user = res.data['user'];
          _privateMessage = res.data['message'];
          _stats = res.data['stats'] ?? [];
          _badges = res.data['badges'] ?? [];
          _personalBests = res.data['personalBests'] ?? [];
          _inventory = res.data['inventory'] ?? [];
          _mood = res.data['mood'];
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Profil hatası: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  int _getLevel(String type) {
    // If stat doesn't exist, default level is 1
    final stat = _stats.firstWhere(
      (s) => s['statType'].toString().toLowerCase() == type.toLowerCase(), 
      orElse: () => {'level': 1}
    );
    return stat['level'] ?? 1;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final storeState = ref.watch(storeProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isOwn ? 'Profilim' : 'Profil', style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (_isOwn)
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
                if (mounted) {
                  _fetchProfile();
                }
              },
            )
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchProfile,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // User Info
            if (_user != null)
              Column(
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.deepPurple.withOpacity(0.2),
                    child: Text(
                      _user!['username'] != null && _user!['username'].toString().isNotEmpty
                          ? _user!['username'][0].toString().toUpperCase()
                          : '?',
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.deepPurple),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '@${_user!['username'] ?? 'Kullanıcı'}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  if (_user!['email'] != null)
                    Text(
                      _user!['email'],
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    ),
                  const SizedBox(height: 24),
                ],
              ),

            if (_privateMessage != null)
              Center(child: Text(_privateMessage!, style: const TextStyle(color: Colors.grey)))
            else ...[
            // Character Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.deepPurple.withOpacity(0.3), width: 2),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4))
                ]
              ),
              child: Column(
                children: [
                  Text(
                    'Karakter Lv.${_isOwn ? storeState.level : _user?['level'] ?? 1}',
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.deepPurpleAccent),
                  ),
                  const SizedBox(height: 4),
                  if (_isOwn)
                    Text('${storeState.totalXp.toInt()} Toplam XP', style: TextStyle(color: Colors.grey.shade600)),
                  const SizedBox(height: 16),
                  PabloAvatar(
                    levels: {for (final s in _stats) s['statType']: s['level']},
                    mood: _mood?['code'],
                    equippedItems: _inventory.where((i) => i['isEquipped'] == true).toList(),
                  ),
                  if (_mood != null)
                    Text(
                      _mood!['message'],
                      textAlign: TextAlign.center,
                      style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey.shade600),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Stats Grid
            const Text('Karakter Statları', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 16,
              runSpacing: 16,
              children: [
                // Dört temel stat hep görünür, diğerleri açıldıysa
                for (final info in trackerInfos.values)
                  if (['legs', 'energy', 'eyes', 'brain'].contains(info.statType) ||
                      _stats.any((s) => s['statType'] == info.statType))
                    _buildStatBadge(info.icon, info.statLabel, _getLevel(info.statType), info.color),
              ],
            ),
            const SizedBox(height: 32),

            // Badges
            const Text('Kazanılan Rozetler', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_badges.isEmpty)
              const Text('Henüz rozet yok.', style: TextStyle(color: Colors.grey))
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: _badges.map((b) => _buildBadgeItem(b['badgeCode'])).toList(),
              ),
            const SizedBox(height: 32),

            // Personal Bests
            const Text('Kişisel Rekorlar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_personalBests.isEmpty)
              const Text('Henüz rekor yok.', style: TextStyle(color: Colors.grey))
            else
              ..._personalBests.map((pb) {
                // Format bestValue
                String formattedValue = pb['bestValue'].toString();
                if (pb['bestValue'] is num) {
                  num val = pb['bestValue'];
                  if (val > 100) {
                    formattedValue = val.toInt().toString();
                  } else {
                    formattedValue = val.toStringAsFixed(1);
                    if (formattedValue.endsWith('.0')) {
                      formattedValue = formattedValue.substring(0, formattedValue.length - 2);
                    }
                  }
                }
                
                return ListTile(
                  leading: const Icon(Icons.emoji_events, color: Colors.amber),
                  title: Text('${pb['statType'].toString().toUpperCase()} Rekoru'),
                  subtitle: Text('En iyi ortalama: $formattedValue'),
                  trailing: const Icon(Icons.star, color: Colors.amber),
                  tileColor: theme.cardColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                );
              }).toList(),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildStatBadge(IconData icon, String label, int level, Color color) {
    return Column(
      children: [
        CircleAvatar(
          radius: 28,
          backgroundColor: color.withOpacity(0.2),
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 8),
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        Text('Lvl $level', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }

  Widget _buildBadgeItem(String code) {
    String title = code.split('_').map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.deepPurple.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.deepPurpleAccent.withOpacity(0.3))
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.military_tech, color: Colors.amber, size: 20),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        ],
      ),
    );
  }
}
