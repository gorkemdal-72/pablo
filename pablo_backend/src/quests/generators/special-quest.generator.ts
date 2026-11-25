import { Injectable } from '@nestjs/common';
import { QuestType, StatType } from '@prisma/client';
import { addDays, toDayStr } from '../../tracking/days';
import { weeklyRatio } from '../../tracking/goals';
import { isMet, roundGoal, TRACKERS } from '../../tracking/trackers';
import { IQuestGenerator, QuestContext, QuestDraft, trackerQuest } from './quest-generator.interface';

export const STREAK_DAYS = 3;
export const SPECIAL_TYPES: QuestType[] = [QuestType.STREAK, QuestType.BALANCE, QuestType.CHALLENGE];

// Aynı anda tek özel görev: duruma en uygun tür seçilir, aynı tür üst üste verilmez
@Injectable()
export class SpecialQuestGenerator implements IQuestGenerator {
  generate(ctx: QuestContext): QuestDraft[] {
    const ratios = ctx.trackers.map(t => weeklyRatio(t, ctx.now));
    const isUnbalanced = Math.max(...ratios) - Math.min(...ratios) > 0.5;

    const streak = this.streak(ctx);
    const balance = this.balance(ctx);
    const challenge = this.challenge(ctx);
    const candidates = (isUnbalanced ? [balance, streak, challenge] : [streak, challenge, balance]).filter(q => q !== null);

    const pick = candidates.find(q => q.type !== ctx.lastSpecial) ?? candidates[0];
    return pick ? [pick] : [];
  }

  // Dün ve önceki gün tutan takipte seriyi sürdür
  private streak(ctx: QuestContext): QuestDraft | null {
    const tracker = ctx.trackers.findLast(t =>
      !TRACKERS[t.type].lowerIsBetter &&
      [1, 2].every(n => isMet(t.type, t.days.get(toDayStr(addDays(ctx.now, -n))), t.goal)));
    if (!tracker) return null;

    const { questText, label } = TRACKERS[tracker.type];
    return trackerQuest(ctx, tracker, {
      title: `Seri: ${label}`,
      description: `İyi gidiyorsun! ${STREAK_DAYS} gün üst üste ${questText(tracker.goal)}.`,
      type: QuestType.STREAK, targetValue: tracker.goal, coin: 30, xp: 150,
    });
  }

  // Aynı gün birden çok takibin otomatik hedefini tuttur
  private balance(ctx: QuestContext): QuestDraft | null {
    if (ctx.trackers.length < 2) return null;
    const count = Math.min(3, ctx.trackers.length);
    const level = Math.round(ctx.trackers.reduce((sum, t) => sum + t.level, 0) / ctx.trackers.length);
    const factor = level * ctx.rewardMultiplier;
    return {
      title: 'Denge Günü',
      description: `Bugün en az ${count} farklı takibin otomatik hedefini tuttur.`,
      type: QuestType.BALANCE,
      statType: StatType.GENERAL,
      trackingType: null,
      difficulty: level,
      targetValue: count,
      coinReward: Math.max(1, Math.round(20 * factor)),
      xpReward: Math.max(1, Math.round(100 * factor)),
    };
  }

  // En iyi gidilen takipte son iki haftanın rekorunu zorla
  private challenge(ctx: QuestContext): QuestDraft | null {
    const tracker = ctx.trackers.findLast(t => TRACKERS[t.type].summable && t.days.size >= 3);
    if (!tracker) return null;

    const { questText, label } = TRACKERS[tracker.type];
    const target = roundGoal(tracker.type, Math.max(tracker.goal * 1.25, ...tracker.days.values()));
    return trackerQuest(ctx, tracker, {
      title: `Meydan Okuma: ${label}`,
      description: `Kendi rekorunla yarış: bugün ${questText(target)}.`,
      type: QuestType.CHALLENGE, targetValue: target, coin: 20, xp: 100,
    });
  }
}
