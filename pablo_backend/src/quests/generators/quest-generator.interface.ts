import { Quest, QuestType } from '@prisma/client';
import { goalRewardFactor, TrackerState } from '../../tracking/goals';
import { TRACKERS } from '../../tracking/trackers';

export interface QuestContext {
  trackers: TrackerState[]; // açık takipler, en çok ihmal edilen başta
  now: Date;
  rewardMultiplier: number; // zorluk modu
  lastSpecial?: QuestType; // son verilen özel görev türü
}

export type QuestDraft = Omit<Quest, 'id' | 'createdAt' | 'rewardItemId'>;

export interface IQuestGenerator {
  generate(ctx: QuestContext): QuestDraft[];
}

// Ödül: stat seviyesi x taban x zorluk modu. Elle kolaylaştırılmış hedef ödülü düşürür.
export function trackerQuest(
  ctx: QuestContext,
  tracker: TrackerState,
  quest: { title: string; description: string; type: QuestType; targetValue: number; coin: number; xp: number },
): QuestDraft {
  const { title, description, type, targetValue, coin, xp } = quest;
  const factor = tracker.level * ctx.rewardMultiplier * goalRewardFactor(tracker);
  return {
    title,
    description,
    type,
    targetValue,
    statType: TRACKERS[tracker.type].questStat,
    trackingType: tracker.type,
    difficulty: tracker.level,
    coinReward: Math.max(1, Math.round(coin * factor)),
    xpReward: Math.max(1, Math.round(xp * factor)),
  };
}
