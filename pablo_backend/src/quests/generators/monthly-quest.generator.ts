import { Injectable } from '@nestjs/common';
import { QuestType } from '@prisma/client';
import { TRACKERS } from '../../tracking/trackers';
import { IQuestGenerator, QuestContext, QuestDraft, trackerQuest } from './quest-generator.interface';

@Injectable()
export class MonthlyQuestGenerator implements IQuestGenerator {
  generate(ctx: QuestContext): QuestDraft[] {
    // Haftalık görev en ihmal edileni seçiyor; aylık, varsa başka bir takibi seçsin
    const summable = ctx.trackers.filter(t => TRACKERS[t.type].summable);
    const tracker = summable[1] ?? summable[0];
    if (!tracker) return [];

    const daysInMonth = new Date(ctx.now.getFullYear(), ctx.now.getMonth() + 1, 0).getDate();
    const daysLeft = daysInMonth - ctx.now.getDate() + 1;
    const { label, questText } = TRACKERS[tracker.type];
    const target = Math.round(tracker.goal * daysLeft * 0.8);
    return [trackerQuest(ctx, tracker, {
      title: `Aylık Hedef: ${label}`,
      description: `Ay sonuna kadar toplam ${questText(target)}.`,
      type: QuestType.MONTHLY, targetValue: target,
      coin: 200 * daysLeft / daysInMonth, xp: 1000 * daysLeft / daysInMonth,
    })];
  }
}
