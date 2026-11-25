import { Injectable, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Quest, QuestType, UserQuest } from '@prisma/client';
import { DailyQuestGenerator } from './generators/daily-quest.generator';
import { SpecialQuestGenerator, SPECIAL_TYPES, STREAK_DAYS } from './generators/special-quest.generator';
import { WeeklyQuestGenerator } from './generators/weekly-quest.generator';
import { MonthlyQuestGenerator } from './generators/monthly-quest.generator';
import { QuestContext } from './generators/quest-generator.interface';
import { QuestProgress, questProgress } from './quest-progress';
import { addXp } from '../tracking/xp';
import { addDays, DAY_MS, endOfDay, startOfDay, toDayStr, virtualNow } from '../tracking/days';
import { DIFFICULTY_RULES, isSick, resolveDifficulty, SICK_REWARD_RATIO } from '../tracking/difficulty';
import { loadTrackerStates, weeklyRatio } from '../tracking/goals';

// Süresi dolan görev 1 gün daha bekler: dünün sensör verisi sabah gelebilir, hazır ödül ertesi gün alınabilir
const GRACE_MS = DAY_MS;

@Injectable()
export class QuestsService {
  constructor(
    private prisma: PrismaService,
    private dailyGen: DailyQuestGenerator,
    private specialGen: SpecialQuestGenerator,
    private weeklyGen: WeeklyQuestGenerator,
    private monthlyGen: MonthlyQuestGenerator,
  ) {}

  // Kullanıcının bu gün/hafta/ay için eksik görevlerini üretir
  private async generateQuestsForUser(userId: string, now: Date): Promise<void> {
    const day = toDayStr(now);
    const monday = addDays(startOfDay(now), -((now.getDay() + 6) % 7));
    const slots = {
      daily: `${userId}_DAILY_${day}`,
      special: `${userId}_SPECIAL_${day}`,
      weekly: `${userId}_WEEKLY_${toDayStr(monday)}`,
      monthly: `${userId}_MONTHLY_${day.slice(0, 7)}`,
    };

    const [existing, specials] = await Promise.all([
      this.prisma.userQuest.findMany({
        where: { id: { in: [`${slots.daily}_0`, `${slots.weekly}_0`, `${slots.monthly}_0`] } },
        select: { id: true },
      }),
      this.prisma.userQuest.findMany({
        where: { userId, quest: { type: { in: SPECIAL_TYPES } } },
        orderBy: { assignedAt: 'desc' },
        take: 1,
        include: { quest: true },
      }),
    ]);
    const has = (slot: string) => existing.some(uq => uq.id === `${slot}_0`);
    const lastSpecial = specials[0];
    const needsSpecial = !lastSpecial?.endDate || lastSpecial.endDate < now;
    if (has(slots.daily) && has(slots.weekly) && has(slots.monthly) && !needsSpecial) return;

    const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
    const { mode } = resolveDifficulty(user, now);
    const states = await loadTrackerStates(this.prisma, userId, now, mode);
    const ctx: QuestContext = {
      trackers: states.filter(s => s.isEnabled).sort((a, b) => weeklyRatio(a, now) - weeklyRatio(b, now)),
      now,
      rewardMultiplier: DIFFICULTY_RULES[mode].reward,
      lastSpecial: lastSpecial?.quest.type,
    };

    const drafts = [
      ...(has(slots.daily) ? [] : this.dailyGen.generate(ctx).map(q => ({ q, slot: slots.daily }))),
      ...(needsSpecial ? this.specialGen.generate(ctx).map(q => ({ q, slot: slots.special })) : []),
      ...(has(slots.weekly) ? [] : this.weeklyGen.generate(ctx).map(q => ({ q, slot: slots.weekly }))),
      ...(has(slots.monthly) ? [] : this.monthlyGen.generate(ctx).map(q => ({ q, slot: slots.monthly }))),
    ];

    const endDates: Partial<Record<QuestType, Date>> = {
      STREAK: endOfDay(addDays(now, STREAK_DAYS - 1)),
      WEEKLY: endOfDay(addDays(monday, 6)),
      MONTHLY: endOfDay(new Date(now.getFullYear(), now.getMonth() + 1, 0)),
    };

    for (const { q, slot } of drafts) {
      const index = drafts.filter(d => d.slot === slot).findIndex(d => d.q === q);
      const isLong = q.type === QuestType.WEEKLY || q.type === QuestType.MONTHLY;
      try {
        await this.prisma.userQuest.create({
          data: {
            // Sabit id: uygulama aynı anda birkaç istek atınca aynı görev iki kez üretilemez
            id: `${slot}_${index}`,
            user: { connect: { id: userId } },
            status: 'ACTIVE',
            assignedAt: now,
            endDate: endDates[q.type] ?? endOfDay(now),
            quest: { create: { ...q, rewardItemId: isLong ? await this.pickTitleReward(userId) : null } },
          },
        });
      } catch (e) {
        if (e.code !== 'P2002') throw e; // diğer istek bu görevi üretmiş
      }
    }
  }

  // Uzun görevlerde yarı ihtimalle, kullanıcıda olmayan bir unvan
  private async pickTitleReward(userId: string): Promise<string | null> {
    if (Math.random() < 0.5) return null;
    const titles = await this.prisma.storeItem.findMany({
      where: { category: 'title', owners: { none: { userId } } },
    });
    return titles.length > 0 ? titles[Math.floor(Math.random() * titles.length)].id : null;
  }

  // Kullanıcının görevleri: aktif (ilerlemesiyle), ödülü hazır ve son 30 günde tamamlananlar
  async getMyQuests(userId: string, dateStr?: string) {
    const now = virtualNow(dateStr);

    await this.evaluateActiveQuests(userId, now);
    await this.prisma.userQuest.updateMany({
      where: {
        userId,
        status: { in: ['ACTIVE', 'READY'] },
        OR: [{ endDate: { lt: new Date(now.getTime() - GRACE_MS) } }, { endDate: null }],
      },
      data: { status: 'FAILED' },
    });
    await this.generateQuestsForUser(userId, now);
    // Yeni görevin hedefi bugünkü veriyle zaten tutmuş olabilir
    const progress = await this.evaluateActiveQuests(userId, now);

    const quests = await this.prisma.userQuest.findMany({
      where: {
        userId,
        OR: [
          { status: 'ACTIVE', endDate: { gte: now } },
          { status: 'READY' },
          { status: 'COMPLETED', completedAt: { gte: addDays(now, -30) } },
        ],
      },
      include: { quest: { include: { rewardItem: true } } },
      orderBy: { assignedAt: 'desc' },
    });
    return quests.map(uq => ({ ...uq, progress: progress.get(uq.id) ?? null }));
  }

  // Görevi tamamlar ve ödülü verir (Sadece READY statüsündeyse alınabilir)
  async completeQuest(userId: string, userQuestId: string, dateStr?: string) {
    const now = virtualNow(dateStr);
    const userQuest = await this.prisma.userQuest.findFirst({
      where: { id: userQuestId, userId, status: 'READY', endDate: { gte: new Date(now.getTime() - GRACE_MS) } },
      include: { quest: { include: { rewardItem: true } } }
    });

    if (!userQuest) {
      throw new BadRequestException('Ödülü alınabilecek hazır bir görev bulunamadı.');
    }

    // 1. Görevi tamamlandı olarak işaretle (status şartı: çift tıklamada ödül iki kez verilmesin)
    const { count } = await this.prisma.userQuest.updateMany({
      where: { id: userQuestId, status: 'READY' },
      data: {
        status: 'COMPLETED',
        completedAt: now
      }
    });
    if (count === 0) {
      throw new BadRequestException('Ödülü alınabilecek hazır bir görev bulunamadı.');
    }

    // 2. Kullanıcıya ödül coin ve XP ver (level XP ile birlikte güncellenir). Pablo hastaysa ödül yarıya iner.
    const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
    const difficulty = resolveDifficulty(user, now);
    const sick = isSick(difficulty, await loadTrackerStates(this.prisma, userId, now, difficulty.mode), now);
    const ratio = sick ? SICK_REWARD_RATIO : 1;
    const coinReward = Math.round(userQuest.quest.coinReward * ratio);
    const xpReward = Math.round(userQuest.quest.xpReward * ratio);
    await this.prisma.user.update({
      where: { id: userId },
      data: { coinBalance: { increment: coinReward } }
    });
    await addXp(this.prisma, userId, xpReward);

    // 3. Eğer görev bir eşya veriyorsa onu da çantasına ekle
    if (userQuest.quest.rewardItemId) {
      // Zaten var mı diye kontrol et (bazı badge'ler duplicate olmasın)
      const existingItem = await this.prisma.userInventory.findUnique({
        where: {
          userId_itemId: {
            userId: userId,
            itemId: userQuest.quest.rewardItemId
          }
        }
      });
      if (!existingItem) {
        await this.prisma.userInventory.create({
          data: {
            userId: userId,
            itemId: userQuest.quest.rewardItemId,
          }
        });
      }
    }

    return { ...userQuest, status: 'COMPLETED', coinReward, xpReward, sick };
  }

  // Aktif görevlerin ilerlemesini hesaplar, tamamlananları READY yapar
  async evaluateActiveQuests(userId: string, now: Date = new Date()): Promise<Map<string, QuestProgress>> {
    const result = new Map<string, QuestProgress>();
    const active = (await this.prisma.userQuest.findMany({
      where: { userId, status: 'ACTIVE', endDate: { gte: new Date(now.getTime() - GRACE_MS) } },
      include: { quest: true },
    })) as (UserQuest & { quest: Quest; endDate: Date })[];
    if (active.length === 0) return result;

    const earliest = new Date(Math.min(...active.map(uq => uq.assignedAt.getTime())));
    const entries = await this.prisma.trackingEntry.findMany({
      where: { userId, date: { gte: startOfDay(earliest) } },
    });
    const values = new Map<string, Map<string, number>>();
    for (const e of entries) {
      if (!values.has(e.type)) values.set(e.type, new Map());
      values.get(e.type)!.set(toDayStr(e.date), e.value);
    }

    for (const uq of active) {
      let dayStates;
      if (uq.quest.type === QuestType.BALANCE) {
        // Hedefler görevin kendi gününe göre
        const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
        dayStates = await loadTrackerStates(this.prisma, userId, uq.endDate, resolveDifficulty(user, uq.endDate).mode);
      }

      const progress = questProgress(uq.quest, { start: uq.assignedAt, end: uq.endDate, now }, values, dayStates);
      result.set(uq.id, progress);
      if (progress.done) {
        await this.prisma.userQuest.updateMany({
          where: { id: uq.id, status: 'ACTIVE' }, // arada ödülü alınmış görevi geri READY yapma
          data: { status: 'READY' },
        });
      }
    }
    return result;
  }
}
