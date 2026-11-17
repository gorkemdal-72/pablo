// Pablo'nun günlük ruh hali: sadece bugünün verisine ve saate bakar, ceza yoktur.
// shortcut: sert sonuçlar (hastalık vb.) yok, Aşama 4 zorluk modlarında eklenecek
export type MoodCode = 'happy' | 'neutral' | 'tired' | 'strained' | 'bored';

export interface Mood {
  code: MoodCode;
  message: string;
}

// today: tür -> bugünkü değer (girilmemiş türler yok sayılır)
export function computeMood(today: Record<string, number>, hour: number): Mood {
  const { steps, focus, sleep, screenTime } = today;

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
  ].filter(Boolean).length;

  if (goodHabits >= 2) {
    return { code: 'happy', message: 'Bugün harikayız! Böyle devam!' };
  }
  if (hour >= 18 && (steps ?? 0) < 1000) {
    return { code: 'bored', message: 'Bugün hiç hareket etmedik... Kısa bir yürüyüşe ne dersin?' };
  }
  return { code: 'neutral', message: 'Bugün neler yapıyoruz?' };
}
