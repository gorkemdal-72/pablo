import { Injectable } from '@nestjs/common';
import { CharacterStat, TrackingEntry, Quest, QuestType, StatType } from '@prisma/client';
import { IQuestGenerator } from './quest-generator.interface';

@Injectable()
export class MonthlyQuestGenerator implements IQuestGenerator {
  generate(userStats: CharacterStat[], recentEntries: TrackingEntry[]): Partial<Quest>[] {
    const quests: Partial<Quest>[] = [];

    const getStatLevel = (type: string) => {
      const stat = userStats.find(s => s.statType === type);
      return stat ? stat.level : 1;
    };

    const brainLevel = getStatLevel('brain');
    quests.push({
      title: 'Aylık Odaklanma Hedefi',
      description: `Bu ay boyunca zihnini geliştirmek için toplam ${brainLevel * 900} dakika odaklan.`,
      type: QuestType.MONTHLY,
      statType: StatType.BRAIN,
      difficulty: brainLevel,
      targetValue: brainLevel * 900,
      coinReward: brainLevel * 200,
      xpReward: brainLevel * 1000,
    });

    return quests;
  }
}
