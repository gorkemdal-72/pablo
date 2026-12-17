import { PrismaService } from '../prisma/prisma.service';

// XP kuralları tek yerde: hem tracking hem quests buradan okur.
export const XP_PER_LEVEL = 5000;

export function calculateXp(type: string, value: number): number {
  if (type === 'steps') return (value / 12000) * 500;
  if (type === 'focus') return (value / 120) * 500;
  if (type === 'sleep') return (Math.min(value, 9) / 8) * 500;
  if (type === 'screenTime') return Math.max(0, ((8 - value) / 8) * 500);
  if (type === 'exercise') return (Math.min(value, 120) / 60) * 500;
  if (type === 'water') return (Math.min(value, 8) / 8) * 200; // elle girilebildiği için düşük
  return 0;
}

export function levelForXp(totalXp: number): number {
  return Math.floor(Math.max(0, totalXp) / XP_PER_LEVEL) + 1;
}

// XP'yi atomik artırır ve level'ı her zaman XP ile uyumlu tutar
export async function addXp(prisma: PrismaService, userId: string, amount: number) {
  const user = await prisma.user.update({
    where: { id: userId },
    data: { totalXp: { increment: amount } },
  });
  const level = levelForXp(user.totalXp);
  if (level !== user.level) {
    await prisma.user.update({ where: { id: userId }, data: { level } });
  }
}
