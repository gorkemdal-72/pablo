import { addDays, startOfDay, toDayStr } from './days';
import { isMet } from './trackers';
import type { TrackerState } from './goals';

export const DIFFICULTIES = ['EASY', 'NORMAL', 'HARD'] as const;
export type Difficulty = (typeof DIFFICULTIES)[number];

// growth: hedef ortancanın kaç katı, reward: görev ödülü çarpanı, maxDrop: stat günde en fazla kaç seviye düşer
export const DIFFICULTY_RULES: Record<Difficulty, { growth: number; reward: number; maxDrop: number }> = {
  EASY: { growth: 0.9, reward: 0.75, maxDrop: 0 },
  NORMAL: { growth: 1.1, reward: 1, maxDrop: 1 },
  HARD: { growth: 1.2, reward: 1.5, maxDrop: 2 },
};

export const SICK_REWARD_RATIO = 0.5;

export interface DifficultyFields {
  difficulty: string;
  difficultySince: Date;
  nextDifficulty: string | null;
  nextDifficultyFrom: Date | null;
}

export interface ActiveDifficulty {
  mode: Difficulty;
  since: Date;
}

// Mod değişikliği ertesi gün geçerli olur; süresi gelen değişiklik okunurken uygulanır, cron gerekmez
export function resolveDifficulty(user: DifficultyFields, now: Date): ActiveDifficulty {
  if (user.nextDifficulty && user.nextDifficultyFrom && now >= user.nextDifficultyFrom) {
    return { mode: user.nextDifficulty as Difficulty, since: user.nextDifficultyFrom };
  }
  return { mode: user.difficulty as Difficulty, since: user.difficultySince };
}

// Zor modda son 2 tamamlanmış günde hiçbir hedef tutmadıysa Pablo hastadır; 1 iyi gün iyileştirir.
// Kayıtlardan her seferinde hesaplanır: dünün verisi geç gelirse hastalık kendiliğinden düzelir.
// Otomatik hedefe bakar, yoksa elle düşük hedef yazıp cezadan kaçılabilirdi.
export function isSick({ mode, since }: ActiveDifficulty, states: TrackerState[], now: Date): boolean {
  if (mode !== 'HARD') return false;
  return [1, 2].every(n => {
    const day = addDays(startOfDay(now), -n);
    if (day < startOfDay(since)) return false;
    return !states.some(s => s.isEnabled && isMet(s.type, s.days.get(toDayStr(day)), s.autoGoal));
  });
}
