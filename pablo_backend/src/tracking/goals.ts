import { PrismaService } from '../prisma/prisma.service';
import { addDays, startOfDay, toDayStr } from './days';
import { Difficulty, DIFFICULTY_RULES } from './difficulty';
import { roundGoal, TRACKERS, TRACKING_TYPES } from './trackers';

const HISTORY_DAYS = 14;
const MIN_HISTORY = 3; // bundan az veriyle kişiye özel hedef kurulmaz

// Bir kullanıcının bir takip türündeki durumu
export interface TrackerState {
  type: string;
  isEnabled: boolean;
  autoGoal: number; // algoritmanın hedefi
  manualGoal: number | null; // kullanıcının yazdığı hedef
  goal: number; // geçerli hedef
  level: number; // stat seviyesi
  days: Map<string, number>; // "YYYY-MM-DD" -> değer (bugün ve önceki 14 gün)
}

function median(values: number[]): number {
  const sorted = [...values].sort((a, b) => a - b);
  const mid = Math.floor(sorted.length / 2);
  return sorted.length % 2 ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2;
}

// Son günlerin ortancasına zorluk payı eklenir. Ortanca, tek bir uç günün hedefi bozmasını engeller.
export function computeGoal(type: string, history: number[], mode: Difficulty): number {
  const { goal, lowerIsBetter } = TRACKERS[type];
  const from = history.length >= MIN_HISTORY ? median(history) : goal.base;
  const { growth } = DIFFICULTY_RULES[mode];
  return roundGoal(type, lowerIsBetter ? from / growth : from * growth);
}

// Elle kolaylaştırılan hedef ödülü de aynı oranda düşürür; zorlaştırmak fazladan ödül vermez
export function goalRewardFactor({ type, goal, autoGoal }: Pick<TrackerState, 'type' | 'goal' | 'autoGoal'>): number {
  return Math.min(1, TRACKERS[type].lowerIsBetter ? autoGoal / goal : goal / autoGoal);
}

// Son 7 tamamlanmış günde hedefe ne kadar yaklaşıldı (0-1). Verisiz gün 0 sayılır.
export function weeklyRatio(state: TrackerState, now: Date): number {
  let sum = 0;
  for (let n = 1; n <= 7; n++) {
    const value = state.days.get(toDayStr(addDays(now, -n)));
    if (value === undefined) continue;
    const ratio = TRACKERS[state.type].lowerIsBetter ? state.autoGoal / Math.max(value, 0.01) : value / state.autoGoal;
    sum += Math.min(1, ratio);
  }
  return sum / 7;
}

// now gününe göre bütün takiplerin durumu (kapalılar dahil)
export async function loadTrackerStates(prisma: PrismaService, userId: string, now: Date, mode: Difficulty): Promise<TrackerState[]> {
  const today = startOfDay(now);
  const [entries, settings, stats] = await Promise.all([
    prisma.trackingEntry.findMany({ where: { userId, date: { gte: addDays(today, -HISTORY_DAYS), lte: today } } }),
    prisma.trackingSetting.findMany({ where: { userId } }),
    prisma.characterStat.findMany({ where: { userId } }),
  ]);

  return TRACKING_TYPES.map(type => {
    const setting = settings.find(s => s.type === type);
    const mine = entries.filter(e => e.type === type);
    const autoGoal = computeGoal(type, mine.filter(e => e.date < today).map(e => e.value), mode);
    const manualGoal = setting?.dailyGoal ?? null;
    return {
      type,
      isEnabled: setting?.isEnabled ?? TRACKERS[type].enabledByDefault,
      autoGoal,
      manualGoal,
      goal: manualGoal ?? autoGoal,
      level: Math.max(1, stats.find(s => s.statType === TRACKERS[type].statType)?.level ?? 1),
      days: new Map(mine.map(e => [toDayStr(e.date), e.value])),
    };
  });
}
