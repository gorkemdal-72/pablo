import { Injectable } from '@nestjs/common';
import { CharacterStat, TrackingEntry, Quest, QuestType, StatType } from '@prisma/client';
import { IQuestGenerator } from './quest-generator.interface';

@Injectable()
export class WeeklyQuestGenerator implements IQuestGenerator {
  generate(userStats: CharacterStat[], recentEntries: TrackingEntry[]): Partial<Quest>[] {
    const quests: Partial<Quest>[] = [];

    const getStatLevel = (type: string) => {
      const stat = userStats.find(s => s.statType === type);
      return stat ? stat.level : 1;
    };

    const legsLevel = getStatLevel('legs');
    quests.push({
      title: 'Haftalık Yürüyüş Maratonu',
      description: `Bu hafta boyunca toplam ${legsLevel * 30000} adım at.`,
      type: QuestType.WEEKLY,
      statType: StatType.LEGS,
      difficulty: legsLevel,
      targetValue: legsLevel * 30000,
      coinReward: legsLevel * 50,
      xpReward: legsLevel * 300,
    });

    return quests;
  }
}
