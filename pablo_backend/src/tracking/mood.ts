// Pablo'nun günlük ruh hali: bugünün verisine ve saate bakar; hastalık zor modun cezasıdır (difficulty.ts)
export type MoodCode = 'sick' | 'happy' | 'neutral' | 'tired' | 'strained' | 'bored';

export interface Mood {
  code: MoodCode;
  message: string;
}

// today: açık takipler için tür -> bugünkü değer (girilmemiş türler yok sayılır)
export function computeMood(today: Record<string, number>, hour: number, { sick = false, tracksSteps = true } = {}): Mood {
  const { steps, focus, sleep, screenTime, exercise, water } = today;

  if (sick) {
    return { code: 'sick', message: 'Hastalandım... Bugün bir hedefini tuttur, yarın iyileşirim. (Görev ödülleri yarıya indi)' };
  }

  if (sleep !== undefined && sleep < 6) {
    return { code: 'tired', message: 'Dün gece az uyuduk, gözlerim kapanıyor... Bu akşam erken yatalım mı?' };
  }
  if (screenTime !== undefined && screenTime >= 6) {
    return { code: 'strained', message: 'Gözlerim yandı! Biraz ekrandan uzaklaşalım mı?' };
  }

  const goodHabits = [
    steps !== undefined && steps >= 6000,
    focus !== undefined && focus >= 60,
    sleep !== undefined && sleep >= 7,
    screenTime !== undefined && screenTime <= 3,
    exercise !== undefined && exercise >= 20,
    water !== undefined && water >= 8,
  ].filter(Boolean).length;

  if (goodHabits >= 2) {
    return { code: 'happy', message: 'Bugün harikayız! Böyle devam!' };
  }
  if (tracksSteps && hour >= 18 && (steps ?? 0) < 1000) {
    return { code: 'bored', message: 'Bugün hiç hareket etmedik... Kısa bir yürüyüşe ne dersin?' };
  }
  return { code: 'neutral', message: 'Bugün neler yapıyoruz?' };
}
