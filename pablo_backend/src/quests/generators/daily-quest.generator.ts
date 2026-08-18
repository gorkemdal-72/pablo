import { Injectable } from '@nestjs/common';
import { CharacterStat, TrackingEntry, Quest, QuestType, StatType } from '@prisma/client';
import { IQuestGenerator } from './quest-generator.interface';

@Injectable()
export class DailyQuestGenerator implements IQuestGenerator {
  generate(userStats: CharacterStat[], recentEntries: TrackingEntry[]): Partial<Quest>[] {
    const quests: Partial<Quest>[] = [];

    // Helper to get stat level, defaults to 1
    const getStatLevel = (type: string) => {
      const stat = userStats.find(s => s.statType === type);
      return stat ? stat.level : 1;
    };

    // 1. LEGS (Bacak)
    const legsLevel = getStatLevel('legs');
    let stepsTarget = 3000;
    if (legsLevel === 2) stepsTarget = 5000;
    else if (legsLevel === 3) stepsTarget = 7500;
    else if (legsLevel === 4) stepsTarget = 10000;
    else if (legsLevel === 5) stepsTarget = 12000;

    quests.push({
      title: 'Günlük Yürüyüş',
      description: `Bacak seviyene (Lv. ${legsLevel}) uygun olarak bugün ${stepsTarget} adım at.`,
      type: QuestType.DAILY,
      statType: StatType.LEGS,
      difficulty: legsLevel,
      targetValue: stepsTarget,
      coinReward: legsLevel * 10,
      xpReward: legsLevel * 50,
    });

    // 2. BRAIN (Beyin)
    const brainLevel = getStatLevel('brain');
    let focusTarget = 30; // dk
    if (brainLevel === 2) focusTarget = 45;
    else if (brainLevel === 3) focusTarget = 60;
    else if (brainLevel === 4) focusTarget = 90;
    else if (brainLevel === 5) focusTarget = 120;

    quests.push({
      title: 'Odaklanma Zamanı',
      description: `Zihnini dinç tutmak için bugün ${focusTarget} dakika odaklan (çalış/oku).`,
      type: QuestType.DAILY,
      statType: StatType.BRAIN,
      difficulty: brainLevel,
      targetValue: focusTarget,
      coinReward: brainLevel * 10,
      xpReward: brainLevel * 50,
    });

    // 3. ENERGY (Uyku)
    const energyLevel = getStatLevel('energy');
    let sleepTarget = 6;
    if (energyLevel >= 3) sleepTarget = 7;
    if (energyLevel === 5) sleepTarget = 8;

    quests.push({
      title: 'Güç Toplama',
      description: `Enerjini korumak için en az ${sleepTarget} saat uyu.`,
      type: QuestType.DAILY,
      statType: StatType.ENERGY,
      difficulty: energyLevel,
      targetValue: sleepTarget,
      coinReward: energyLevel * 10,
      xpReward: energyLevel * 50,
    });

    return quests;
  }
}
