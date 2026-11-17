import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/health_service.dart';
import '../../../core/services/app_usage_service.dart';
import '../../../core/network/api_client.dart';
import '../../auth/providers/auth_provider.dart';
import '../../store/providers/store_provider.dart';
import '../../quests/providers/quests_provider.dart';
import '../../store/presentation/store_screen.dart';
import '../../character/presentation/pablo_avatar.dart';
import '../../focus/presentation/focus_timer_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> with WidgetsBindingObserver {
  int _todaySteps = 0;
  num _todayFocus = 0;
  num _todaySleep = 0;
  num _todayScreenTime = 0;
  num _todayXp = 0;

  // app_usage izin yoksa her çağrıda Ayarlar'ı açıyor; izin görülene kadar oturumda en fazla 2 kez dene
  int _screenTimeTries = 0;
  bool _screenTimeGranted = false;
  // İzin ekranından dönüş "resumed" tetikler; açılıştaki senkronla üst üste binmesin
  bool _isSyncing = false;
  // Uyku telefondan geldiyse elle giriş gizlenir
  bool _sleepFromSensor = false;
  // Sunucunun hesapladığı ruh hali: {code, message}
  Map? _mood;

  // "Gün Atlat" sadece debug sürümünde var, release'de offset hep 0
  int _virtualDaysOffset = 0;
  DateTime get _currentVirtualDate => DateTime.now().add(Duration(days: _virtualDaysOffset));
  // Sunucu takvim gününü YYYY-MM-DD olarak bekliyor
  String get _dayStr => _currentVirtualDate.toIso8601String().substring(0, 10);

  // 4 Farklı Karakter Seviyesi
  int _legsLevel = 1;
  int _energyLevel = 1;
  int _eyesLevel = 1;
  int _brainLevel = 1;
  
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
      _syncSensors().then((_) => _fetchTodayEntries());
    }
  }

  // Adım ve ekran süresini telefondan okuyup sunucuya yazar (sadece gerçek "bugün" için)
  Future<void> _syncSensors() async {
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    if (!isAndroid || _virtualDaysOffset != 0 || _isSyncing) return;

    _isSyncing = true;
    try {
      await HealthService.requestPermissions();

      final steps = await HealthService.getTodaySteps();
      if (steps > 0) await _syncEntryToBackend('steps', steps, source: 'sensor');

      final sleepHours = await HealthService.getLastNightSleepHours();
      if (sleepHours > 0) await _syncEntryToBackend('sleep', sleepHours, source: 'sensor');

      if (_screenTimeGranted || _screenTimeTries < 2) {
        _screenTimeTries++;
        final hours = await AppUsageService.getTodayScreenTime();
        if (hours > 0) {
          _screenTimeGranted = true;
          await _syncEntryToBackend('screenTime', hours, source: 'sensor');
        }
      }
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> _initData() async {
    try {
      // initState sırasında (widget tree build olurken) provider state'ini doğrudan değiştirmek hataya yol açar, bu yüzden Future.microtask kullanıyoruz.
      Future.microtask(() => ref.read(storeProvider.notifier).fetchStoreData());
      
      await _fetchTodayEntries();
    } catch (e) {
      print("Init Data genel hatası: \$e");
    } finally {
      if (mounted) {
        setState(() { _isLoading = false; });
      }
    }
    // İzin ekranları yükleme ekranını bekletmesin diye ekran açıldıktan sonra
    await _syncSensors();
    await _fetchTodayEntries();
  }

  Future<void> _fetchTodayEntries() async {
    try {
      final entriesResponse = await ApiClient.dio.get('/tracking/entries/today', queryParameters: {'date': _dayStr});
      final entries = entriesResponse.data as List;
      
      num getValue(String t) {
        final entry = entries.firstWhere((e) => e['type'] == t, orElse: () => null);
        return entry != null ? entry['value'] : 0;
      }

      if (mounted) {
        setState(() {
          _todaySteps = getValue('steps').toInt();
          _todayFocus = getValue('focus');
          _todaySleep = getValue('sleep');
          _todayScreenTime = getValue('screenTime');
          // XP sunucuda hesaplanıyor, burada sadece topluyoruz
          _todayXp = entries.fold<num>(0, (sum, e) => sum + (e['xp'] ?? 0));
          _sleepFromSensor = entries.any((e) => e['type'] == 'sleep' && e['source'] == 'sensor');
        });
      }
    } catch (e) {
      print("Bugünün verileri alınamadı: $e");
    }
    // Ruh hali ve statlar bugünkü veriye bağlı, birlikte yenilenir
    await _fetchCharacterStats();
  }

  // Başarılıysa null, değilse kullanıcıya gösterilecek hata mesajını döndürür
  Future<String?> _syncEntryToBackend(String type, num value, {String source = 'manual'}) async {
    try {
      await ApiClient.dio.post('/tracking/entry', data: {
        'type': type,
        'value': value,
        'date': _dayStr,
        'source': source,
      });
      // Veri güncellendiğinde global XP'yi de yenilemek için store'u fetch et
      ref.read(storeProvider.notifier).fetchStoreData();

      // Aynı zamanda backend'de quest'ler tamamlanmış olabilir, quest havuzunu da yenile!
      ref.read(questsProvider.notifier).fetchQuests();
      return null;
    } catch (e) {
      print("$type senkronizasyon hatası: $e");
      return ApiClient.errorMessage(e);
    }
  }

  Future<void> _fetchCharacterStats() async {
    try {
      final response = await ApiClient.dio.get('/tracking/profile', queryParameters: {'date': _dayStr});
      final profile = response.data;
      final stats = profile['stats'] as List;
      
      int getLevel(String type) {
        final stat = stats.firstWhere((s) => s['statType'] == type, orElse: () => {'level': 0});
        return stat['level'];
      }
      
      if (mounted) {
        setState(() {
          _legsLevel = getLevel('legs');
          _energyLevel = getLevel('energy');
          _eyesLevel = getLevel('eyes');
          _brainLevel = getLevel('brain');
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
                final error = await _syncEntryToBackend(type, type == 'focus' ? _todayFocus + val : val);
                if (!context.mounted) return;
                if (error != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
                  return;
                }
                await _fetchTodayEntries();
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
            if (!_sleepFromSensor)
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
    await _fetchTodayEntries();
    ref.read(storeProvider.notifier).fetchStoreData();
    ref.read(questsProvider.notifier).fetchQuests();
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
        _virtualDaysOffset++;
        _todaySteps = 0;
        _todayFocus = 0;
        _todaySleep = 0;
        _todayScreenTime = 0;
      });

      // 2. Yeni tarihi backend'e gönderiyoruz
      await ApiClient.dio.post('/tracking/simulate-day', data: {
        'date': _currentVirtualDate.toIso8601String()
      });
      
      // 3. Yeni statüleri çekiyoruz
      await _fetchCharacterStats();
      
      // 4. Store'u ve global XP'yi yenile
      ref.read(storeProvider.notifier).fetchStoreData();
      ref.read(questsProvider.notifier).fetchQuests();
      
      if (mounted) {
        Navigator.pop(context); // close dialog
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gün atlatıldı! Yeni tarih: ${_currentVirtualDate.toString().split(' ')[0]}'),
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      legsLevel: _legsLevel,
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatBadge(Icons.directions_walk, 'Bacak', _legsLevel, Colors.teal),
                        _buildStatBadge(Icons.bedtime, 'Enerji', _energyLevel, Colors.blue),
                        _buildStatBadge(Icons.remove_red_eye, 'Göz', _eyesLevel, Colors.green),
                        _buildStatBadge(Icons.psychology, 'Beyin', _brainLevel, Colors.orange),
                      ],
                    )
                  ],
                ),
              ),
              const SizedBox(height: 24),
              
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Günlük Performans', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(child: _buildTrackerCard('Adım', _todaySteps, 10000, 'adım', Colors.greenAccent)),
                          const SizedBox(width: 16),
                          Expanded(child: _buildTrackerCard('Odak', _todayFocus, 120, 'dk', Colors.orangeAccent, onTap: _openFocusTimer)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(child: _buildTrackerCard('Uyku', _todaySleep, 8, 'saat', Colors.blueAccent)),
                          const SizedBox(width: 16),
                          Expanded(child: _buildTrackerCard('Ekran', _todayScreenTime, 4, 'saat', Colors.purpleAccent, isReverse: true)),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackerCard(String title, num value, num target, String unit, Color color, {bool isReverse = false, VoidCallback? onTap}) {
    double progress;
    if (target > 0) {
      if (isReverse) {
        // Ekran süresi için hedef 4 saat, azsa iyi, çoksa kötü. Biz progressi doluluk olarak değil uyarı olarak verebiliriz
        // Ya da basitçe doluluk oranı (0 ile 1 arası). 4 saati geçince %100 dolar.
        progress = (value / target).clamp(0.0, 1.0).toDouble();
      } else {
        progress = (value / target).clamp(0.0, 1.0).toDouble();
      }
    } else {
      progress = 0;
    }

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
          Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                    color: (isReverse && progress == 1.0) ? Colors.redAccent : color,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(value.toStringAsFixed(value is int || value == value.roundToDouble() ? 0 : 1), 
                         style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                    Text('/ $target', style: TextStyle(color: Colors.grey.shade500, fontSize: 9)),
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
