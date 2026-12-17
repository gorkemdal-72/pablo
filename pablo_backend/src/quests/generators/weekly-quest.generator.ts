import { Injectable } from '@nestjs/common';
import { QuestType } from '@prisma/client';
import { TRACKERS } from '../../tracking/trackers';
import { IQuestGenerator, QuestContext, QuestDraft, trackerQuest } from './quest-generator.interface';

@Injectable()
export class WeeklyQuestGenerator implements IQuestGenerator {
  generate(ctx: QuestContext): QuestDraft[] {
    const tracker = ctx.trackers.find(t => TRACKERS[t.type].summable);
    if (!tracker) return [];

    // Hafta ortasında başlayan hedefi de ödülü de kalan gün kadar
    const daysLeft = 7 - ((ctx.now.getDay() + 6) % 7);
    const { label, questText } = TRACKERS[tracker.type];
    const target = Math.round(tracker.goal * daysLeft * 0.9);
    return [trackerQuest(ctx, tracker, {
      title: `Haftalık Maraton: ${label}`,
      description: `Pazar gününe kadar toplam ${questText(target)}.`,
      type: QuestType.WEEKLY, targetValue: target, coin: 50 * daysLeft / 7, xp: 300 * daysLeft / 7,
    })];
  }
}
