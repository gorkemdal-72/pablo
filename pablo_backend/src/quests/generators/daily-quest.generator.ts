import { Injectable } from '@nestjs/common';
import { QuestType } from '@prisma/client';
import { addDays, toDayStr } from '../../tracking/days';
import { isMet, roundGoal, TRACKERS } from '../../tracking/trackers';
import { IQuestGenerator, QuestContext, QuestDraft, trackerQuest } from './quest-generator.interface';

const DAILY_COUNT = 3;

// En çok ihmal edilen takiplerden 3 günlük görev. Son 3 gündür tutmayan takipte görev kolaylaşır (RECOVERY).
@Injectable()
export class DailyQuestGenerator implements IQuestGenerator {
  generate(ctx: QuestContext): QuestDraft[] {
    return ctx.trackers.slice(0, DAILY_COUNT).map(tracker => {
      const { type, goal, days } = tracker;
      const { questTitle, questText, lowerIsBetter } = TRACKERS[type];

      const struggling = days.size > 0 && [1, 2, 3].every(n => !isMet(type, days.get(toDayStr(addDays(ctx.now, -n))), goal));
      if (struggling) {
        const target = roundGoal(type, goal * (lowerIsBetter ? 1.3 : 0.7));
        return trackerQuest(ctx, tracker, {
          title: `Toparlanma: ${questTitle}`,
          description: `Son günlerde zorlandık, küçük bir adımla dönelim: bugün ${questText(target)}.`,
          type: QuestType.RECOVERY, targetValue: target, coin: 10, xp: 50,
        });
      }
      return trackerQuest(ctx, tracker, {
        title: questTitle,
        description: `Bugünkü hedefin: ${questText(goal)}.`,
        type: QuestType.DAILY, targetValue: goal, coin: 10, xp: 50,
      });
    });
  }
}
