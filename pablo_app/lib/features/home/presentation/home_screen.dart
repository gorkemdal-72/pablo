import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/app_clock.dart';
import '../../../core/services/health_service.dart';
import '../../../core/services/app_usage_service.dart';
import '../../../core/network/api_client.dart';
import '../../auth/providers/auth_provider.dart';
import '../../store/providers/store_provider.dart';
import '../../quests/providers/quests_provider.dart';
import '../../store/presentation/store_screen.dart';
import '../../character/presentation/pablo_avatar.dart';
import '../../focus/presentation/focus_timer_screen.dart';
import '../../trackers/providers/trackers_provider.dart';
import '../../trackers/tracker_info.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  Map<String, num> _today = {}; // takip türü -> bugünkü değer
  num _todayXp = 0;

  // app_usage izin yoksa her çağrıda Ayarlar'ı açıyor; izin görülene kadar oturumda en fazla 2 kez dene
  int _screenTimeTries = 0;
  bool _screenTimeGranted = false;
  // İzin ekranından dönüş "resumed" tetikler; açılıştaki senkronla üst üste binmesin
  bool _isSyncing = false;
  bool _pastDaysSynced = false;
  // Telefondan gelen türlerde elle giriş gizlenir
  Set<String> _sensorTypes = {};
  // Sunucunun hesapladığı ruh hali: {code, message}
  Map? _mood;

  Map<String, int> _levels = {}; // stat -> seviye

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Uygulamaya geri dönülünce adımlar artmış olabilir
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _syncSensors();
    }
  }

  // Açık takipleri telefondan okuyup sunucuya yazar (gün atlatılmadıysa), sonra ekranı yeniler
  Future<void> _syncSensors() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      if (isAndroid && AppClock.offsetDays == 0) {
        final trackers = ref.read(trackersProvider);
        final types = trackers.enabled.map((t) => t['type'] as String).toList();
        await HealthService.requestPermissions(types);

        // Dün uygulama son kapandıktan sonraki veri kaybolmasın: açılışta önceki 2 gün de tamamlanır
        final now = DateTime.now();
        for (var ago = 0; ago <= (_pastDaysSynced ? 0 : 2); ago++) {
          final day = DateTime(now.year, now.month, now.day - ago);
          for (final type in types) {
            if (type != 'screenTime') {
              final value = await HealthService.read(type, day);
              if (value > 0) await _postEntry(type, value, source: 'sensor', day: AppClock.dayStr(day));
            }
          }
          // İzin yokken her deneme Ayarlar'ı açar: geçmiş günler sadece izin görüldüyse
          if (types.contains('screenTime') && (ago == 0 || _screenTimeGranted)) await _syncScreenTime(day);
        }
        _pastDaysSynced = true;
      }
    } finally {
      _isSyncing = false;
    }
    if (mounted) await _refreshAll();
  }

  Future<void> _syncScreenTime(DateTime day) async {
    if (!_screenTimeGranted && _screenTimeTries >= 2) return;
    _screenTimeTries++;
    final hours = await AppUsageService.getScreenTime(day);
    if (hours > 0) {
      _screenTimeGranted = true;
      await _postEntry('screenTime', hours, source: 'sensor', day: AppClock.dayStr(day));
    }
  }

  // Veri değişince hedefler, görevler, XP ve ruh hali de değişebilir
  Future<void> _refreshAll() async {
    ref.read(storeProvider.notifier).fetchStoreData();
    ref.read(questsProvider.notifier).fetchQuests();
    await ref.read(trackersProvider.notifier).refresh();
    await _fetchTodayEntries();
  }

  Future<void> _initData() async {
    try {
      // initState sırasında (widget tree build olurken) provider state'ini doğrudan değiştirmek hataya yol açar, bu yüzden Future.microtask kullanıyoruz.
      await Future.microtask(_refreshAll);
    } catch (e) {
      print("Init Data genel hatası: $e");
    } finally {
      if (mounted) {
        setState(() { _isLoading = false; });
      }
    }
    // İzin ekranları yükleme ekranını bekletmesin diye ekran açıldıktan sonra
    if (mounted) await _syncSensors();
  }

  Future<void> _fetchTodayEntries() async {
    try {
      final entriesResponse = await ApiClient.dio.get('/tracking/entries/today', queryParameters: {'date': AppClock.today});
      final entries = entriesResponse.data as List;
      
      if (mounted) {
        setState(() {
          _today = {for (final e in entries) e['type']: e['value']};
          // XP sunucuda hesaplanıyor, burada sadece topluyoruz
          _todayXp = entries.fold<num>(0, (sum, e) => sum + (e['xp'] ?? 0));
          _sensorTypes = {for (final e in entries) if (e['source'] == 'sensor') e['type']};
        });
      }
    } catch (e) {
      print("Bugünün verileri alınamadı: $e");
    }
    // Ruh hali ve statlar bugünkü veriye bağlı, birlikte yenilenir
    await _fetchCharacterStats();
  }

  // Başarılıysa null, değilse kullanıcıya gösterilecek hata mesajını döndürür
  Future<String?> _postEntry(String type, num value, {String source = 'manual', String? day}) async {
    try {
      await ApiClient.dio.post('/tracking/entry', data: {
        'type': type,
        'value': value,
        'date': day ?? AppClock.today,
        'source': source,
      });
      return null;
    } catch (e) {
      print("$type senkronizasyon hatası: $e");
      return ApiClient.errorMessage(e);
    }
  }

  Future<void> _fetchCharacterStats() async {
    try {
      final response = await ApiClient.dio.get('/tracking/profile', queryParameters: {'date': AppClock.today});
      final profile = response.data;
      final stats = profile['stats'] as List;
      
      if (mounted) {
        setState(() {
          _levels = {for (final s in stats) s['statType']: s['level']};
          _mood = profile['mood'];
        });
      }
    } catch (e) {
      print("Profil çekme hatası: $e");
    }
  }

  void _showManualEntryDialog(String title, String hint, String suffix, String type) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: hint,
            suffixText: suffix
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () async {
              final val = num.tryParse(controller.text.replaceAll(',', '.')) ?? 0;
              if (val > 0) {
                // Odak elle girişi, sayacın kaydettiği süreyi silmesin diye günün toplamına eklenir
                final error = await _postEntry(type, type == 'focus' ? (_today['focus'] ?? 0) + val : val);
                if (!context.mounted) return;
                if (error != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
                  return;
                }
                await _refreshAll();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kayıt başarılı!')));
                  Navigator.pop(context);
                }
              }
            }, 
            child: const Text('Kaydet')
          ),
        ],
      ),
    );
  }

  void _showAddMenu() {
    final trackers = ref.read(trackersProvider);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            // Adım ve ekran süresi telefondan otomatik geliyor; elle giriş sadece debug/emülatör için
            if (kDebugMode)
              ListTile(
                leading: const Icon(Icons.directions_walk, color: Colors.green),
                title: const Text('Adım Ekle (Test)'),
                onTap: () {
                  Navigator.pop(context);
                  _showManualEntryDialog('Adım Sayısı', 'Kaç adım attın?', 'adım', 'steps');
                },
              ),
            if (trackers.isEnabled('focus')) ...[
              ListTile(
                leading: const Icon(Icons.timer, color: Colors.orange),
                title: const Text('Odak Sayacı Başlat'),
                onTap: () {
                  Navigator.pop(context);
                  _openFocusTimer();
                },
              ),
              // Telefonsuz çalışma (kütüphane vb.) için; sayaçla birlikte günün toplamına eklenir
              ListTile(
                leading: const Icon(Icons.edit_note, color: Colors.orange),
                title: const Text('Odak Süresi Ekle (elle)'),
                onTap: () {
                  Navigator.pop(context);
                  _showManualEntryDialog('Odak Süresi', 'Kaç dakika eklensin?', 'dk', 'focus');
                },
              ),
            ],
            // Su kartına dokunmak bir bardak ekler; burası yanlış dokunuşu düzeltmek için
            if (trackers.isEnabled('water') && !_sensorTypes.contains('water'))
              ListTile(
                leading: const Icon(Icons.water_drop, color: Colors.lightBlue),
                title: const Text('Su Toplamını Düzelt'),
                onTap: () {
                  Navigator.pop(context);
                  _showManualEntryDialog('Su', 'Bugün toplam kaç bardak içtin?', 'bardak', 'water');
                },
              ),
            if (trackers.isEnabled('sleep') && !_sensorTypes.contains('sleep'))
              ListTile(
                leading: const Icon(Icons.bedtime, color: Colors.blue),
                title: const Text('Uyku Süresi Ekle'),
                onTap: () {
                  Navigator.pop(context);
                  _showManualEntryDialog('Uyku Süresi', 'Dün gece kaç saat uyudun?', 'saat', 'sleep');
                },
              ),
            if (kDebugMode)
              ListTile(
                leading: const Icon(Icons.phone_android, color: Colors.purple),
                title: const Text('Ekran Süresi Ekle (Test)'),
                onTap: () {
                  Navigator.pop(context);
                  _showManualEntryDialog('Ekran Süresi', 'Kaç saat telefona baktın?', 'saat', 'screenTime');
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openFocusTimer() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const FocusTimerScreen()));
    if (mounted) await _refreshAll();
  }

  Future<void> _addGlass() async {
    final total = (_today['water'] ?? 0) + 1;
    setState(() => _today = {..._today, 'water': total}); // art arda dokunuşlar birbirini ezmesin
    final error = await _postEntry('water', total);
    if (!mounted) return;
    if (error != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    await _refreshAll();
  }

  Widget _buildStatBadge(IconData icon, String label, int level, Color color) {
    return Column(
      children: [
        CircleAvatar(
          backgroundColor: color.withOpacity(0.2),
          child: Icon(icon, color: color),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Text('Lvl $level', style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
      ],
    );
  }

  // Şapka/gözlük karakterin üstünde çiziliyor; görseli olmayanlar (unvanlar) etiket olarak kalır
  Widget _buildEquippedTitles(List equipped) {
    final titles = equipped.where((e) => e['item']['assetUrl'] == null).toList();
    if (titles.isEmpty) return const SizedBox();

    return Column(
      children: [
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: titles.map((e) {
            final item = e['item'];
            return Chip(
              label: Text(item['name'], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              backgroundColor: Colors.purple.shade50,
            );
          }).toList(),
        ),
      ],
    );
  }

  Future<void> _simulateDay() async {
    try {
      showDialog(
        context: context, 
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator())
      );
      
      // 1. Önce lokalde gün atlıyoruz
      setState(() {
        AppClock.offsetDays++;
        _today = {};
      });

      // 2. Yeni tarihi backend'e gönderiyoruz
      await ApiClient.dio.post('/tracking/simulate-day', data: {
        'date': AppClock.now.toIso8601String()
      });
      
      // 3. Yeni günün verilerini, hedeflerini ve görevlerini çekiyoruz
      await _refreshAll();

      if (mounted) {
        Navigator.pop(context); // close dialog
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gün atlatıldı! Yeni tarih: ${AppClock.today}'),
        ));
      }
    } catch (e) {
      if (mounted) Navigator.pop(context); // close dialog
      print("Gün atlatma hatası: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final trackers = ref.watch(trackersProvider).enabled.where((t) => trackerInfos.containsKey(t['type'])).toList();
    // Ayarlardan yeni takip açılınca izni istenip verisi hemen okunsun
    ref.listen(
      trackersProvider.select((s) => s.enabled.map((t) => t['type']).join(',')),
      (_, __) => _syncSensors(),
    );
    final equipped = ref.watch(storeProvider).inventory.where((i) => i['isEquipped'] == true).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pablo'),
        actions: [
          if (kDebugMode)
            IconButton(
              icon: const Icon(Icons.fast_forward, color: Colors.greenAccent),
              tooltip: 'Gün Atlat (Test)',
              onPressed: _simulateDay,
            ),
          ActionChip(
            avatar: const Text('🪙'),
            label: Text('${ref.watch(storeProvider).coinBalance}', style: const TextStyle(fontWeight: FontWeight.bold)),
            backgroundColor: Colors.amber.shade100,
            side: BorderSide.none,
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen()));
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          )
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddMenu,
        icon: const Icon(Icons.add),
        label: const Text('Veri Ekle'),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _syncSensors,
          child: ListView(
            // Alt boşluk: "Veri Ekle" düğmesi son kartı örtmesin
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 88),
            children: [
              // --- Karakter ve Yeni Statüler Alanı ---
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.deepPurple.withOpacity(0.3), width: 2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Karakter Lv.${ref.watch(storeProvider).level}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.deepPurple),
                    ),
                    Text(
                      '${ref.watch(storeProvider).totalXp.toInt()} XP',
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 12),
                    PabloAvatar(
                      legsLevel: _levels['legs'] ?? 1,
                      mood: _mood?['code'],
                      equippedItems: equipped,
                      size: 120,
                    ),
                    if (_mood != null)
                      Text(
                        _mood!['message'],
                        textAlign: TextAlign.center,
                        style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey.shade700),
                      ),
                    // Kuşanılan Eşyalar
                    _buildEquippedTitles(equipped),
                    
                    const Divider(height: 32),
                    Wrap(
                      alignment: WrapAlignment.spaceEvenly,
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        for (final info in trackers.map((t) => trackerInfos[t['type']]!))
                          _buildStatBadge(info.icon, info.statLabel, _levels[info.statType] ?? 1, info.color),
                      ],
                    )
                  ],
                ),
              ),
              const SizedBox(height: 24),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(child: Text('Günlük Performans', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text('+${_todayXp.toInt()} XP', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                  )
                ],
              ),
              const SizedBox(height: 12),
              
              // --- Takip Edilen Veriler ---
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 16,
                crossAxisSpacing: 16,
                childAspectRatio: 1.4,
                children: [
                  for (final t in trackers)
                    _buildTrackerCard(
                      trackerInfos[t['type']]!,
                      _today[t['type']] ?? 0,
                      t['goal'],
                      isReverse: t['type'] == 'screenTime',
                      onTap: t['type'] == 'focus'
                          ? _openFocusTimer
                          : (t['type'] == 'water' && !_sensorTypes.contains('water') ? _addGlass : null),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackerCard(TrackerInfo info, num value, num target, {bool isReverse = false, VoidCallback? onTap}) {
    final progress = target > 0 ? (value / target).clamp(0.0, 1.0).toDouble() : 0.0;

    final card = Container(
      padding: const EdgeInsets.all(8), // Reduced from 12
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(info.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4), // Reduced from 8
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 60, // Reduced from 70
                  height: 60,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 6,
                    backgroundColor: Colors.grey.withOpacity(0.2),
                    color: (isReverse && value > target) ? Colors.redAccent : info.color,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(formatAmount(isReverse ? (value * 10).round() / 10 : value),
                         style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text('/ ${formatAmount(target)}', style: TextStyle(color: Colors.grey.shade500, fontSize: 9)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: card);
  }
}
