import { computeGoal, goalRewardFactor, TrackerState } from './goals';
import { isSick, resolveDifficulty } from './difficulty';
import { statLevel } from './trackers';
import { addDays, startOfDay, toDayStr } from './days';

describe('computeGoal', () => {
  it('az veriyle temel hedefi kullanır', () => {
    expect(computeGoal('steps', [20000, 20000], 'NORMAL')).toBe(6500); // 6000 x 1.1
  });

  it('ortancaya göre kurar, tek uç gün bozmaz', () => {
    expect(computeGoal('steps', [5000, 5000, 40000], 'NORMAL')).toBe(5500);
  });

  it('zorluk modu hedefi değiştirir', () => {
    const history = [5000, 5000, 5000];
    expect(computeGoal('steps', history, 'EASY')).toBe(4500);
    expect(computeGoal('steps', history, 'HARD')).toBe(6000);
  });

  it('ekran süresinde zor mod daha düşük hedef demektir', () => {
    expect(computeGoal('screenTime', [6, 6, 6], 'HARD')).toBe(5);
    expect(computeGoal('screenTime', [6, 6, 6], 'EASY')).toBe(6.5);
  });

  it('sağlık sınırlarının dışına çıkmaz', () => {
    expect(computeGoal('sleep', [4, 4, 4], 'NORMAL')).toBe(6.5);
    expect(computeGoal('sleep', [10, 10, 10], 'HARD')).toBe(8.5);
  });
});

it('elle kolaylaştırılan hedef ödülü düşürür, zorlaştırmak artırmaz', () => {
  expect(goalRewardFactor({ type: 'steps', goal: 2000, autoGoal: 8000 })).toBe(0.25);
  expect(goalRewardFactor({ type: 'steps', goal: 12000, autoGoal: 8000 })).toBe(1);
  expect(goalRewardFactor({ type: 'screenTime', goal: 8, autoGoal: 4 })).toBe(0.5);
});

it('stat seviyesi ekran süresinde ters çalışır', () => {
  expect([0, 3000, 11999, 12000].map(v => statLevel('steps', v))).toEqual([1, 2, 4, 5]);
  expect([9, 8, 3, 2].map(v => statLevel('screenTime', v))).toEqual([1, 2, 4, 5]);
});

describe('zorluk modu', () => {
  const now = new Date(2026, 10, 23, 12);
  const daysAgo = (n: number) => addDays(startOfDay(now), -n);
  const user = { difficulty: 'NORMAL', difficultySince: daysAgo(30), nextDifficulty: 'HARD', nextDifficultyFrom: daysAgo(-1) };

  it('değişiklik ertesi gün geçerli olur', () => {
    expect(resolveDifficulty(user, now).mode).toBe('NORMAL');
    expect(resolveDifficulty(user, daysAgo(-1))).toEqual({ mode: 'HARD', since: daysAgo(-1) });
  });

  const steps = (values: Record<number, number>, isEnabled = true): TrackerState[] => [{
    type: 'steps', isEnabled, autoGoal: 5000, manualGoal: 2000, goal: 2000, level: 1,
    days: new Map(Object.entries(values).map(([n, v]) => [toDayStr(daysAgo(+n)), v])),
  }];
  const hard = { mode: 'HARD' as const, since: daysAgo(10) };

  it('iki gün ihmal hasta eder, sadece zor modda', () => {
    expect(isSick(hard, steps({}), now)).toBe(true);
    expect(isSick({ ...hard, mode: 'NORMAL' }, steps({}), now)).toBe(false);
  });

  it('dünkü iyi gün iyileştirir, bugünkü yarın iyileştirir', () => {
    expect(isSick(hard, steps({ 1: 6000 }), now)).toBe(false);
    expect(isSick(hard, steps({ 0: 6000 }), now)).toBe(true);
  });

  it('düşük elle hedef veya kapalı takip cezadan kurtarmaz', () => {
    expect(isSick(hard, steps({ 1: 3000, 2: 3000 }), now)).toBe(true);
    expect(isSick(hard, steps({ 1: 6000 }, false), now)).toBe(true);
  });

  it('zor moda geçmeden önceki günler sayılmaz', () => {
    expect(isSick({ mode: 'HARD', since: daysAgo(1) }, steps({}), now)).toBe(false);
  });
});
