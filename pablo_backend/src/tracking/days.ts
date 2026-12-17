// Takvim günü yardımcıları: hepsi sunucu saatinde, gün = o günün 00:00'ı
export const DAY_MS = 24 * 60 * 60 * 1000;

// "YYYY-MM-DD..." -> o takvim gününün 00:00'ı
export function parseDay(dateStr: string): Date {
  const [y, m, d] = dateStr.slice(0, 10).split('-').map(Number);
  return new Date(y, m - 1, d);
}

// Date -> "YYYY-MM-DD"
export function toDayStr(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

export function startOfDay(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

export function endOfDay(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), d.getDate(), 23, 59, 59, 999);
}

export function addDays(d: Date, n: number): Date {
  const result = new Date(d);
  result.setDate(result.getDate() + n);
  return result;
}

// Debug'daki "Gün Atlat" için: istemcinin gönderdiği gün, production'da yok sayılır
export function virtualNow(dateStr?: string): Date {
  const now = new Date();
  if (!dateStr || process.env.NODE_ENV === 'production') return now;
  const day = parseDay(dateStr);
  day.setHours(now.getHours(), now.getMinutes());
  return day;
}
