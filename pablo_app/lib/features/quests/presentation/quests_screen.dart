import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/quests_provider.dart';

class QuestsScreen extends ConsumerWidget {
  const QuestsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questsState = ref.watch(questsProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Görevler', style: TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: questsState.isLoading 
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: () => ref.read(questsProvider.notifier).fetchQuests(),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                Text('Aktif Görevlerim', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: theme.primaryColor)),
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final activeQuests = questsState.myQuests.where((q) => q['status'] != 'COMPLETED').toList();
                    final completedQuests = questsState.myQuests.where((q) => q['status'] == 'COMPLETED').toList();

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (activeQuests.isEmpty && completedQuests.isEmpty)
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(32.0),
                              child: Column(
                                children: [
                                  Icon(Icons.assignment_outlined, size: 64, color: Colors.grey.shade400),
                                  const SizedBox(height: 16),
                                  const Text('Şu an aktif bir görevin yok.', style: TextStyle(color: Colors.grey, fontSize: 16)),
                                ],
                              ),
                            ),
                          ),

                        if (activeQuests.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
                            child: Text('Aktif Görevler', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          ),
                          ...activeQuests.map((uq) => _buildQuestCard(context, ref, theme, uq)),
                        ],

                        if (completedQuests.isNotEmpty) ...[
                          const Padding(
                            padding: EdgeInsets.only(top: 24.0, bottom: 8.0, left: 4.0, right: 4.0),
                            child: Text('Tamamlananlar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
                          ),
                          ...completedQuests.map((uq) => _buildQuestCard(context, ref, theme, uq)),
                        ],
                      ],
                    );
                  }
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

    Color typeColor = Colors.purpleAccent;
    IconData typeIcon = Icons.star;
    if (quest['statType'] == 'LEGS') {
      typeColor = Colors.teal;
      typeIcon = Icons.directions_walk;
    } else if (quest['statType'] == 'BRAIN') {
      typeColor = Colors.orange;
      typeIcon = Icons.psychology;
    } else if (quest['statType'] == 'ENERGY') {
      typeColor = Colors.blue;
      typeIcon = Icons.bedtime;
    } else if (quest['statType'] == 'EYES') {
      typeColor = Colors.green;
      typeIcon = Icons.remove_red_eye;
    }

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
                      Text(
                        quest['title'], 
                        style: TextStyle(
                          fontSize: 16, 
                          fontWeight: FontWeight.bold,
                          decoration: isCompleted ? TextDecoration.lineThrough : null,
                          color: isCompleted ? Colors.green : (isReady ? Colors.orange : null)
                        )
                      ),
                      const SizedBox(height: 4),
                      Text(
                        quest['description'], 
                        style: TextStyle(
                          fontSize: 13, 
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade700
                        )
                      ),
                    ],
                  ),
                ),
              ],
            ),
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
                    onPressed: () {
                      ref.read(questsProvider.notifier).completeQuest(uq['id']);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(quest['rewardItem'] != null 
                            ? 'Tebrikler! +${quest['coinReward']} Coin, +${quest['xpReward']} XP ve "${quest['rewardItem']['name']}" kazandınız!' 
                            : 'Tebrikler! +${quest['coinReward']} Coin ve +${quest['xpReward']} XP kazandınız! 🪙'),
                        backgroundColor: Colors.orange,
                      ));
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
