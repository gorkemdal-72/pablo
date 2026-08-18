import { Injectable } from '@nestjs/common';
import { CharacterStat, TrackingEntry, Quest, QuestType, StatType } from '@prisma/client';
import { IQuestGenerator } from './quest-generator.interface';

@Injectable()
export class RecoveryQuestGenerator implements IQuestGenerator {
  generate(userStats: CharacterStat[], recentEntries: TrackingEntry[]): Partial<Quest>[] {
    const quests: Partial<Quest>[] = [];
    
    // Check if any stat is level 1, give them a recovery quest
    const weakStats = userStats.filter(s => s.level === 1);
    
    for (const weak of weakStats) {
      if (weak.statType === 'eyes') {
        quests.push({
          title: 'Gözlerini Dinlendir',
          description: 'Göz statün çok düştü! Bugün ekran süreni 6 saatin altında tutarak toparlanmaya başla.',
          type: QuestType.RECOVERY,
          statType: StatType.EYES,
          difficulty: 2,
          targetValue: 6,
          coinReward: 30,
          xpReward: 150,
        });
      } else if (weak.statType === 'legs') {
        quests.push({
          title: 'Harekete Geç',
          description: 'Son günlerde çok hareketsiz kaldın. Toparlanmak için kısa bir yürüyüş yapıp en az 4000 adım at.',
          type: QuestType.RECOVERY,
          statType: StatType.LEGS,
          difficulty: 2,
          targetValue: 4000,
          coinReward: 30,
          xpReward: 150,
        });
      }
    }

    return quests;
  }
}
