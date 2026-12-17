import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/trackers_provider.dart';
import '../tracker_info.dart';

const _difficulties = {
  'EASY': ('Kolay', 'Hedefler rahat, statlar düşmez. Görev ödülleri %75.'),
  'NORMAL': ('Normal', 'Hedefler seni biraz zorlar. İhmalde statlar günde 1 seviye düşebilir.'),
  'HARD': ('Zor', 'Hedefler yüksek, ödüller %150. Statlar günde 2 seviye düşebilir, 2 gün ihmalde Pablo hastalanır.'),
};

class TrackerSettingsScreen extends ConsumerStatefulWidget {
  const TrackerSettingsScreen({super.key});

  @override
  ConsumerState<TrackerSettingsScreen> createState() => _TrackerSettingsScreenState();
}

class _TrackerSettingsScreenState extends ConsumerState<TrackerSettingsScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => _run(ref.read(trackersProvider.notifier).refresh()));
  }

  Future<void> _run(Future<String?> request) async {
    final error = await request;
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error)));
    }
  }

  void _editGoal(Map tracker) {
    final type = tracker['type'] as String;
    final unit = trackerInfos[type]!.unit;
    final controller = TextEditingController(text: formatAmount(tracker['goal']));
    final notifier = ref.read(trackersProvider.notifier);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${trackerInfos[type]!.label} hedefi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Günlük hedef (${formatAmount(tracker['minGoal'])}-${formatAmount(tracker['maxGoal'])})',
                suffixText: unit,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Otomatik hedefin: ${formatAmount(tracker['autoGoal'])} $unit. Daha kolay bir hedef görev ödülünü de azaltır. Değişiklik yarınki görevlerde geçerli olur.',
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          if (tracker['manualGoal'] != null)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                _run(notifier.setGoal(type, null));
              },
              child: const Text('Otomatiğe dön'),
            ),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('İptal')),
          ElevatedButton(
            onPressed: () {
              final goal = num.tryParse(controller.text.trim().replaceAll(',', '.'));
              if (goal == null) return;
              Navigator.pop(context);
              _run(notifier.setGoal(type, goal));
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackersProvider);
    final notifier = ref.read(trackersProvider.notifier);
    final selected = state.nextDifficulty ?? state.difficulty;

    return Scaffold(
      appBar: AppBar(title: const Text('Takipler ve Zorluk')),
      body: !state.isLoaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Zorluk', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: _difficulties.entries
                      .map((e) => ButtonSegment(value: e.key, label: Text(e.value.$1)))
                      .toList(),
                  selected: {selected},
                  onSelectionChanged: (value) => _run(notifier.setDifficulty(value.first)),
                ),
                const SizedBox(height: 8),
                Text(_difficulties[selected]!.$2),
                if (state.nextDifficulty != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Yarından itibaren geçerli. Bugün hâlâ: ${_difficulties[state.difficulty]!.$1}.',
                      style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                    ),
                  ),
                const Divider(height: 32),
                const Text('Takipler', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                const Text(
                  'Kapalı takip için görev verilmez, statı değişmez.',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                for (final tracker in state.trackers) _buildTracker(tracker, notifier),
              ],
            ),
    );
  }

  Widget _buildTracker(Map tracker, TrackersNotifier notifier) {
    final type = tracker['type'] as String;
    final info = trackerInfos[type];
    if (info == null) return const SizedBox(); // sunucu daha yeni olabilir
    final isEnabled = tracker['isEnabled'] == true;
    final source = tracker['manualGoal'] == null ? 'otomatik' : 'elle';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(info.icon, color: isEnabled ? info.color : Colors.grey),
      title: Text(info.label),
      subtitle: Text('Hedef: ${formatAmount(tracker['goal'])} ${info.unit} ($source)'),
      onTap: isEnabled ? () => _editGoal(tracker) : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.edit, size: 20),
            tooltip: '${info.label} hedefini değiştir',
            onPressed: isEnabled ? () => _editGoal(tracker) : null,
          ),
          Semantics(
            label: '${info.label} takibi',
            child: Switch(value: isEnabled, onChanged: (value) => _run(notifier.setEnabled(type, value))),
          ),
        ],
      ),
    );
  }
}
