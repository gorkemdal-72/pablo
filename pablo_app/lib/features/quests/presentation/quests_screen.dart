import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../trackers/tracker_info.dart';
import '../providers/quests_provider.dart';

const _typeLabels = {
  'DAILY': 'Günlük',
  'WEEKLY': 'Haftalık',
  'MONTHLY': 'Aylık',
  'RECOVERY': 'Toparlanma',
  'STREAK': 'Seri',
  'BALANCE': 'Denge',
  'CHALLENGE': 'Meydan Okuma',
};

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questsState = ref.watch(questsProvider);
    final theme = Theme.of(context);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          title: const Text('Görevler', style: TextStyle(fontWeight: FontWeight.bold)),
          elevation: 0,
          backgroundColor: Colors.transparent,
          bottom: TabBar(
            labelColor: theme.primaryColor,
            unselectedLabelColor: Colors.grey,
            indicatorColor: theme.primaryColor,
            tabs: const [
              Tab(text: 'Aktif Görevler'),
              Tab(text: 'Geçmiş & Tamamlananlar'),
            ],
          ),
        ),
        body: questsState.isLoading 
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              children: [
                // Aktif Görevler Tab
                RefreshIndicator(
                  onRefresh: () => ref.read(questsProvider.notifier).fetchQuests(),
                  child: Builder(
                    builder: (context) {
                      final activeQuests = questsState.myQuests.where((q) => q['status'] != 'COMPLETED').toList();
                      
                      if (activeQuests.isEmpty) {
                        return ListView(
                          padding: const EdgeInsets.all(32.0),
                          children: [
                            const SizedBox(height: 64),
                            Icon(Icons.assignment_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 16),
                            const Center(child: Text('Şu an aktif bir görevin yok.', style: TextStyle(color: Colors.grey, fontSize: 16))),
                          ],
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        itemCount: activeQuests.length,
                        itemBuilder: (context, index) {
                          return _buildQuestCard(context, ref, theme, activeQuests[index]);
                        },
                      );
                    }
                  ),
                ),
                // Tamamlananlar Tab
                RefreshIndicator(
                  onRefresh: () => ref.read(questsProvider.notifier).fetchQuests(),
                  child: Builder(
                    builder: (context) {
                      final completedQuests = questsState.myQuests.where((q) => q['status'] == 'COMPLETED').toList();
                      
                      if (completedQuests.isEmpty) {
                        return ListView(
                          padding: const EdgeInsets.all(32.0),
                          children: [
                            const SizedBox(height: 64),
                            Icon(Icons.history, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 16),
                            const Center(child: Text('Henüz tamamlanmış bir görev yok.', style: TextStyle(color: Colors.grey, fontSize: 16))),
                          ],
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        itemCount: completedQuests.length,
                        itemBuilder: (context, index) {
                          return _buildQuestCard(context, ref, theme, completedQuests[index]);
                        },
                      );
                    }
                  ),
                ),
              ],
            ),
      ),
    );
  }

  Widget _buildQuestCard(BuildContext context, WidgetRef ref, ThemeData theme, dynamic uq) {
    final isDark = theme.brightness == Brightness.dark;
    final quest = uq['quest'];
    final isCompleted = uq['status'] == 'COMPLETED';
    final isReady = uq['status'] == 'READY';
    final isActive = uq['status'] == 'ACTIVE';
    final progress = uq['progress'];

    final info = trackerInfos[quest['trackingType']];
    final typeColor = info?.color ?? Colors.purpleAccent;
    final typeIcon = info?.icon ?? Icons.star;
    final typeLabel = _typeLabels[quest['type']] ?? 'Görev';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isCompleted 
            ? (isDark ? Colors.green.withOpacity(0.15) : Colors.green.shade50)
            : (isReady ? (isDark ? Colors.orange.withOpacity(0.15) : Colors.orange.shade50) : theme.cardColor),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCompleted ? Colors.green.withOpacity(0.5) : (isReady ? Colors.orange.withOpacity(0.5) : typeColor.withOpacity(0.3)),
          width: 1.5
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 4)
          )
        ]
      ),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isCompleted ? Colors.green.withOpacity(0.2) : (isReady ? Colors.orange.withOpacity(0.2) : typeColor.withOpacity(0.2)),
                  child: Icon(isCompleted ? Icons.check : (isReady ? Icons.redeem : typeIcon), color: isCompleted ? Colors.green : (isReady ? Colors.orange : typeColor)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              quest['title'], 
                              style: TextStyle(
                                fontSize: 16, 
                                fontWeight: FontWeight.bold,
                                decoration: isCompleted ? TextDecoration.lineThrough : null,
                                color: isCompleted ? Colors.green : (isReady ? Colors.orange : null)
                              )
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(typeLabel, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: theme.primaryColor)),
                          )
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        quest['description'], 
                        style: TextStyle(
                          fontSize: 13, 
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade700
                        )
                      ),
                      if (uq['endDate'] != null && !isCompleted)
                        Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Builder(
                            builder: (context) {
                              final DateTime date = DateTime.parse(uq['endDate']).toLocal();
                              final String formattedDate = "${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year.toString().substring(2)}";
                              return Text(
                                "Bitiş: $formattedDate",
                                style: const TextStyle(fontSize: 11, color: Colors.redAccent, fontWeight: FontWeight.bold),
                              );
                            }
                          )
                        )
                    ],
                  ),
                ),
              ],
            ),
            if (isActive && progress != null) ...[
              const SizedBox(height: 12),
              Semantics(
                label: 'İlerleme',
                value: '${formatAmount(progress['value'])} / ${formatAmount(progress['target'])}',
                child: LinearProgressIndicator(
                  value: (progress['value'] / progress['target']).clamp(0.0, 1.0).toDouble(),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(4),
                  color: typeColor,
                  backgroundColor: typeColor.withOpacity(0.15),
                ),
              ),
              const SizedBox(height: 4),
              ExcludeSemantics(
                child: Text(
                  // Ekran süresi görevi gün bitince sonuçlanır
                  '${formatAmount(progress['value'])} / ${formatAmount(progress['target'])}'
                  '${quest['trackingType'] == 'screenTime' ? ' (gün bitince sonuçlanır)' : ''}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.monetization_on, size: 16, color: Colors.amber.shade600),
                          const SizedBox(width: 4),
                          Text('+${quest['coinReward']} Coin', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber.shade600, fontSize: 13)),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.flash_on, size: 16, color: Colors.orangeAccent),
                          const SizedBox(width: 4),
                          Text('+${quest['xpReward']} XP', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orangeAccent, fontSize: 13)),
                        ],
                      ),
                      if (quest['rewardItem'] != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.badge, size: 16, color: Colors.purpleAccent),
                            const SizedBox(width: 4),
                            Text('${quest['rewardItem']['name']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.purpleAccent, fontSize: 13)),
                          ],
                        ),
                    ],
                  ),
                ),
                if (isActive)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12)
                    ),
                    child: Text(
                      'Devam Ediyor',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black54),
                    ),
                  )
                else if (isReady)
                  ElevatedButton(
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final message = await ref.read(questsProvider.notifier).completeQuest(uq['id']);
                      messenger.showSnackBar(SnackBar(content: Text(message), backgroundColor: Colors.orange));
                    },
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0)),
                    child: const Text('Ödülü Al', style: TextStyle(fontWeight: FontWeight.bold)),
                  )
                else if (isCompleted)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green,
                      borderRadius: BorderRadius.circular(12)
                    ),
                    child: const Text(
                      'Tamamlandı',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                  )
              ],
            )
          ],
        ),
      ),
    );
  }
}
