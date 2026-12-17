import { StatType } from '@prisma/client';

// Takip türlerinin bütün kuralları tek yerde (XP hariç: xp.ts)
export interface TrackerConfig {
  statType: string; // karakter statı
  questStat: StatType;
  label: string;
  maxValue: number; // bir gün için gerçekçi üst sınır
  sensorOnly?: boolean; // elle girilemez
  lowerIsBetter?: boolean; // ekran süresi: az olan iyi, sonuç gün bitince belli olur
  summable?: boolean; // haftalık/aylık toplam hedefi anlamlı mı
  enabledByDefault: boolean;
  levels: [number, number, number, number]; // 2., 3., 4. ve 5. stat seviyesi için 7 günlük ortalama
  goal: { base: number; min: number; max: number; step: number };
  questTitle: string;
  questText: (n: number) => string;
}

export const TRACKERS: Record<string, TrackerConfig> = {
  steps: {
    statType: 'legs', questStat: StatType.LEGS, label: 'Adım',
    maxValue: 60000, sensorOnly: true, summable: true, enabledByDefault: true,
    levels: [3000, 6000, 9000, 12000],
    goal: { base: 6000, min: 2000, max: 15000, step: 250 },
    questTitle: 'Günlük Yürüyüş', questText: n => `${n} adım at`,
  },
  focus: {
    statType: 'brain', questStat: StatType.BRAIN, label: 'Odak',
    maxValue: 480, summable: true, enabledByDefault: true,
    levels: [30, 60, 90, 120],
    goal: { base: 30, min: 10, max: 240, step: 5 },
    questTitle: 'Odaklanma Zamanı', questText: n => `${n} dakika odaklan`,
  },
  sleep: {
    statType: 'energy', questStat: StatType.ENERGY, label: 'Uyku',
    maxValue: 14, enabledByDefault: true,
    levels: [5, 6, 7, 8],
    // Sağlık sınırı: algoritma az uyuyana az uyku hedefi koymasın
    goal: { base: 7, min: 6.5, max: 8.5, step: 0.25 },
    questTitle: 'Güç Toplama', questText: n => `en az ${n} saat uyu`,
  },
  screenTime: {
    statType: 'eyes', questStat: StatType.EYES, label: 'Ekran',
    maxValue: 24, sensorOnly: true, lowerIsBetter: true, enabledByDefault: true,
    levels: [8, 6, 4, 2],
    goal: { base: 5, min: 2, max: 8, step: 0.5 },
    questTitle: 'Göz Dinlendirme', questText: n => `ekran süreni ${n} saatin üstüne çıkarma`,
  },
  exercise: {
    statType: 'strength', questStat: StatType.GENERAL, label: 'Egzersiz',
    maxValue: 300, sensorOnly: true, summable: true, enabledByDefault: false,
    levels: [10, 20, 30, 45],
    goal: { base: 20, min: 10, max: 90, step: 5 },
    questTitle: 'Antrenman', questText: n => `${n} dakika egzersiz yap`,
  },
  water: {
    statType: 'vitality', questStat: StatType.GENERAL, label: 'Su',
    maxValue: 20, summable: true, enabledByDefault: false,
    levels: [3, 5, 7, 8],
    goal: { base: 8, min: 4, max: 10, step: 1 }, // bardak (200 ml)
    questTitle: 'Su Molası', questText: n => `${n} bardak su iç`,
  },
};

export const TRACKING_TYPES = Object.keys(TRACKERS);

// 7 günlük ortalamadan stat seviyesi (1-5)
export function statLevel(type: string, avg: number): number {
  const { levels, lowerIsBetter } = TRACKERS[type];
  return 1 + levels.filter(limit => (lowerIsBetter ? avg <= limit : avg >= limit)).length;
}

export function isMet(type: string, value: number | undefined, goal: number): boolean {
  if (value === undefined) return false;
  return TRACKERS[type].lowerIsBetter ? value <= goal : value > 0 && value >= goal;
}

// Hedefi türün adımına yuvarlar ve sınırların içinde tutar
export function roundGoal(type: string, value: number): number {
  const { min, max, step } = TRACKERS[type].goal;
  return Math.min(max, Math.max(min, Math.round(value / step) * step));
}
