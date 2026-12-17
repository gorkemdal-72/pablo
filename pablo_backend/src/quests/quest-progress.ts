import { Quest } from '@prisma/client';
import { addDays, startOfDay, toDayStr } from '../tracking/days';
import { TrackerState } from '../tracking/goals';
import { isMet, TRACKERS } from '../tracking/trackers';

export interface QuestProgress {
  value: number;
  target: number;
  done: boolean;
}

interface QuestWindow {
  start: Date;
  end: Date; // son günün 23:59:59'u
  now: Date;
}

// Görev kendi gün(ler)inin kayıtlarına bakar; başka güne girilen veri bugünün görevini tamamlamaz.
// values: tür -> gün -> değer, dayStates: BALANCE görevinin günündeki takip durumları
export function questProgress(
  quest: Pick<Quest, 'type' | 'trackingType' | 'targetValue'>,
  { start, end, now }: QuestWindow,
  values: Map<string, Map<string, number>>,
  dayStates: TrackerState[] = [],
): QuestProgress {
  const target = quest.targetValue;
  const isDayOver = now > end;
  const valueOn = (type: string, day: Date) => values.get(type)?.get(toDayStr(day));

  if (quest.type === 'BALANCE') {
    const value = dayStates.filter(s =>
      s.isEnabled &&
      // Ekran süresi gün bitmeden "az" sayılmaz
      (!TRACKERS[s.type].lowerIsBetter || isDayOver) &&
      isMet(s.type, valueOn(s.type, end), s.autoGoal)).length;
    return { value, target, done: value >= target };
  }

  const type = quest.trackingType;
  if (!type) return { value: 0, target, done: false };

  const days: Date[] = [];
  for (let day = startOfDay(start); day <= end; day = addDays(day, 1)) days.push(day);

  if (quest.type === 'WEEKLY' || quest.type === 'MONTHLY') {
    const value = days.reduce((sum, day) => sum + (valueOn(type, day) ?? 0), 0);
    return { value, target, done: value >= target };
  }

  if (quest.type === 'STREAK') {
    const value = days.filter(day => isMet(type, valueOn(type, day), target)).length;
    return { value, target: days.length, done: value === days.length };
  }

  const value = valueOn(type, end);
  return {
    value: value ?? 0,
    target,
    done: isMet(type, value, target) && (!TRACKERS[type].lowerIsBetter || isDayOver),
  };
}
