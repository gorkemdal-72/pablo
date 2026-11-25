import { addDays, endOfDay, startOfDay, toDayStr } from '../tracking/days';
import { TrackerState } from '../tracking/goals';
import { DailyQuestGenerator } from './generators/daily-quest.generator';
import { SpecialQuestGenerator } from './generators/special-quest.generator';
import { WeeklyQuestGenerator } from './generators/weekly-quest.generator';
import { questProgress } from './quest-progress';

const now = new Date(2026, 10, 25, 12); // çarşamba
const day = (n: number) => toDayStr(addDays(now, n));

// values: bugüne göre gün farkı -> değer
const tracker = (type: string, goal: number, values: Record<number, number> = {}, level = 2): TrackerState => ({
  type, isEnabled: true, autoGoal: goal, manualGoal: null, goal, level,
  days: new Map(Object.entries(values).map(([n, v]) => [day(+n), v])),
});
const ctx = (trackers: TrackerState[], extra = {}) => ({ trackers, now, rewardMultiplier: 1, ...extra });

describe('görev üretimi', () => {
  it('en fazla 3 günlük görev verir, zorlanılan takipte kolaylaştırır', () => {
    const quests = new DailyQuestGenerator().generate(ctx([
      tracker('steps', 5000, { [-1]: 1000 }), tracker('focus', 30), tracker('sleep', 7), tracker('screenTime', 4),
    ]));
    expect(quests.map(q => [q.type, q.targetValue])).toEqual([['RECOVERY', 3500], ['DAILY', 30], ['DAILY', 7]]);
  });

  it('zor mod ödülü artırır', () => {
    const [quest] = new DailyQuestGenerator().generate(ctx([tracker('steps', 5000)], { rewardMultiplier: 1.5 }));
    expect([quest.coinReward, quest.xpReward]).toEqual([30, 150]);
  });

  it('süren seri varsa STREAK, aynı tür üst üste gelmez', () => {
    const trackers = [tracker('steps', 5000, { [-1]: 6000, [-2]: 6000, [-3]: 100 })];
    const gen = new SpecialQuestGenerator();
    expect(gen.generate(ctx(trackers))[0].type).toBe('STREAK');
    expect(gen.generate(ctx(trackers, { lastSpecial: 'STREAK' }))[0]).toMatchObject({ type: 'CHALLENGE', targetValue: 6250 });
  });

  it('takipler arası fark büyükse BALANCE', () => {
    const good = Object.fromEntries([1, 2, 3, 4, 5, 6, 7].map(n => [-n, 6000]));
    expect(new SpecialQuestGenerator().generate(ctx([tracker('focus', 30), tracker('steps', 5000, good)]))[0])
      .toMatchObject({ type: 'BALANCE', targetValue: 2, trackingType: null });
  });

  it('tek yeni takipte uygun özel görev yoksa vermez', () => {
    expect(new SpecialQuestGenerator().generate(ctx([tracker('screenTime', 4)]))).toEqual([]);
  });

  it('haftalık hedef kalan güne göre', () => {
    const [quest] = new WeeklyQuestGenerator().generate(ctx([tracker('sleep', 7), tracker('steps', 5000)]));
    expect(quest).toMatchObject({ trackingType: 'steps', targetValue: 22500 }); // çarşamba: 5 gün
  });
});

describe('questProgress', () => {
  const today = { start: startOfDay(now), end: endOfDay(now), now };
  const values = (type: string, byDay: Record<number, number>) =>
    new Map([[type, new Map(Object.entries(byDay).map(([n, v]) => [day(+n), v]))]]);
  const quest = (type: any, trackingType: string | null, targetValue: number) => ({ type, trackingType, targetValue });

  it('dünün verisi bugünün görevini tamamlamaz', () => {
    expect(questProgress(quest('DAILY', 'sleep', 7), today, values('sleep', { [-1]: 9 })).done).toBe(false);
    expect(questProgress(quest('DAILY', 'sleep', 7), today, values('sleep', { 0: 9 })).done).toBe(true);
  });

  it('ekran süresi görevi gün bitmeden tamamlanmaz', () => {
    const entries = values('screenTime', { 0: 0.5 });
    expect(questProgress(quest('DAILY', 'screenTime', 4), today, entries).done).toBe(false);
    expect(questProgress(quest('DAILY', 'screenTime', 4), { ...today, now: addDays(now, 1) }, entries).done).toBe(true);
  });

  it('haftalık toplam görevin verildiği günü de sayar', () => {
    const window = { start: now, end: endOfDay(addDays(now, 4)), now };
    expect(questProgress(quest('WEEKLY', 'steps', 9000), window, values('steps', { [-1]: 8000, 0: 4000, 1: 5000 })))
      .toEqual({ value: 9000, target: 9000, done: true });
  });

  it('seri bütün günleri ister', () => {
    const window = { start: now, end: endOfDay(addDays(now, 2)), now };
    expect(questProgress(quest('STREAK', 'steps', 5000), window, values('steps', { 0: 6000, 1: 4000, 2: 6000 })))
      .toEqual({ value: 2, target: 3, done: false });
  });

  it('denge: kapalı takip ve gün içi ekran süresi sayılmaz', () => {
    const entries = new Map([...values('steps', { 0: 6000 }), ...values('focus', { 0: 60 }), ...values('screenTime', { 0: 1 })]);
    const states = [tracker('steps', 5000), { ...tracker('focus', 30), isEnabled: false }, tracker('screenTime', 4)];
    expect(questProgress(quest('BALANCE', null, 2), today, entries, states).value).toBe(1);
  });
});
