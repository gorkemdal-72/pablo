import { Injectable, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { UserQuest, Quest, StoreItem } from '@prisma/client';
import { DailyQuestGenerator } from './generators/daily-quest.generator';
import { RecoveryQuestGenerator } from './generators/recovery-quest.generator';
import { WeeklyQuestGenerator } from './generators/weekly-quest.generator';
import { MonthlyQuestGenerator } from './generators/monthly-quest.generator';
import { IQuestGenerator } from './generators/quest-generator.interface';
import { addXp } from '../tracking/xp';

@Injectable()
export class QuestsService {
  private generators: IQuestGenerator[];

  constructor(
    private prisma: PrismaService,
    private dailyGen: DailyQuestGenerator,
    private recoveryGen: RecoveryQuestGenerator,
    private weeklyGen: WeeklyQuestGenerator,
    private monthlyGen: MonthlyQuestGenerator,
  ) {
    this.generators = [dailyGen, recoveryGen, weeklyGen, monthlyGen];
  }

  // Kullanıcı için görevleri üretir (Generate)
  async generateQuestsForUser(userId: string, targetDate?: Date): Promise<void> {
    const today = targetDate ? new Date(targetDate) : new Date();
    today.setHours(0, 0, 0, 0);

    // 1. Süresi dolmuş (veya eski sistemden kalma) tamamlanmamış görevleri temizle
    await this.prisma.userQuest.deleteMany({
      where: {
        userId,
        status: { in: ['ACTIVE', 'READY'] },
        OR: [
          { endDate: { lt: today } },
          { endDate: null }
        ]
      }
    });

    const stats = await this.prisma.characterStat.findMany({ where: { userId } });
    
    const sevenDaysAgo = new Date();
    sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);
    const recentEntries = await this.prisma.trackingEntry.findMany({
      where: { userId, date: { gte: sevenDaysAgo } }
    });

    // Kullanıcının mevcut aktif görev tiplerini kontrol et ki aynısından bir daha üretmeyelim
    const currentActive = await this.prisma.userQuest.findMany({
      where: { userId, status: { in: ['ACTIVE', 'READY'] } },
      include: { quest: true }
    });
    
    const hasDaily = currentActive.some(uq => uq.quest.type === 'DAILY' || uq.quest.type === 'RECOVERY');
    const hasWeekly = currentActive.some(uq => uq.quest.type === 'WEEKLY');
    const hasMonthly = currentActive.some(uq => uq.quest.type === 'MONTHLY');

    const newQuestsData = [];
    
    if (!hasDaily) {
      newQuestsData.push(...this.dailyGen.generate(stats, recentEntries));
      newQuestsData.push(...this.recoveryGen.generate(stats, recentEntries));
    }
    if (!hasWeekly) {
      newQuestsData.push(...this.weeklyGen.generate(stats, recentEntries));
    }
    if (!hasMonthly) {
      newQuestsData.push(...this.monthlyGen.generate(stats, recentEntries));
    }

    if (newQuestsData.length === 0) return; // Üretilecek görev yok

    const titles = await this.prisma.storeItem.findMany({ where: { category: 'title' } });
    const randomTitle = titles.length > 0 ? titles[Math.floor(Math.random() * titles.length)] : null;
    let badgeGiven = false;

    for (const q of newQuestsData) {
      let rewardId = null;
      if (!badgeGiven && randomTitle && Math.random() > 0.5) {
        rewardId = randomTitle.id;
        badgeGiven = true;
      }

      const createdQuest = await this.prisma.quest.create({
        data: {
          title: q.title!,
          description: q.description!,
          type: q.type,
          statType: q.statType,
          difficulty: q.difficulty,
          targetValue: q.targetValue!,
          coinReward: q.coinReward,
          xpReward: q.xpReward,
          rewardItemId: rewardId,
        }
      });
      
      let endDate = targetDate ? new Date(targetDate) : new Date();
      endDate.setHours(23, 59, 59, 999);
      if (q.type === 'WEEKLY') {
        const day = endDate.getDay();
        const diff = endDate.getDate() - day + (day === 0 ? -6 : 1) + 6;
        endDate.setDate(diff);
      } else if (q.type === 'MONTHLY') {
        endDate = new Date(endDate.getFullYear(), endDate.getMonth() + 1, 0, 23, 59, 59, 999);
      }

      await this.prisma.userQuest.create({
        data: {
          userId,
          questId: createdQuest.id,
          status: 'ACTIVE',
          endDate: endDate
        }
      });
    }
  }

  // Henüz alınmamış veya tamamlanmış görevleri (havuzu) getirir
  async getAvailableQuests(userId: string) {
    return this.prisma.quest.findMany({
      where: {
        userQuests: {
          // Görevler kişiye özel üretiliyor; başka birine atanmış görevler havuzda görünmemeli
          none: {
            OR: [{ userId: { not: userId } }, { status: 'ACTIVE' }]
          }
        }
      }
    });
  }

  // Kullanıcının üstlendiği görevleri getirir
  async getMyQuests(userId: string, autoGenerate: boolean = true): Promise<(UserQuest & { quest: Quest & { rewardItem: StoreItem | null } })[]> {
    const today = new Date();
    
    // Önce süresi dolmuş aktif/ready görevleri temizle
    await this.prisma.userQuest.deleteMany({
      where: {
        userId,
        status: { in: ['ACTIVE', 'READY'] },
        OR: [
          { endDate: { lt: today } },
          { endDate: null }
        ]
      }
    });

    const thirtyDaysAgo = new Date(today);
    thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

    const quests = await this.prisma.userQuest.findMany({
      where: { 
        userId,
        OR: [
          { status: { in: ['ACTIVE', 'READY'] } }, // Tüm aktifler
          { status: 'COMPLETED', completedAt: { gte: thirtyDaysAgo } } // Son 30 günün tamamlananları
        ]
      },
      include: { 
        quest: {
          include: { rewardItem: true }
        } 
      },
      orderBy: { assignedAt: 'desc' }
    });

    if (autoGenerate) {
      const hasDailyActive = quests.some(q => (q.status === 'ACTIVE' || q.status === 'READY') && q.quest.type === 'DAILY');
      // Eğer hiç günlük görev yoksa (hepsini bitirmiş olsa bile, gün değişmişse yeni üretmeli miyiz?
      // "Eğer hiç aktif görevi yoksa" mantığı yerine, "Bugün üretilmiş günlük görev yoksa" yapalım
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      const hasGeneratedToday = quests.some(q => q.assignedAt >= today && q.quest.type === 'DAILY');
      
      if (!hasGeneratedToday && !hasDailyActive) {
        await this.generateQuestsForUser(userId);
        return this.getMyQuests(userId, false);
      }
    }

    return quests;
  }

  // Bir görevi kullanıcının listesine (Aktif olarak) ekler
  async assignQuest(userId: string, questId: string) {
    const existing = await this.prisma.userQuest.findFirst({
      where: { userId, questId, status: 'ACTIVE' }
    });

    if (existing) {
      throw new BadRequestException('Bu görev zaten aktif olarak listenizde.');
    }

    const ownedByOther = await this.prisma.userQuest.findFirst({
      where: { questId, userId: { not: userId } }
    });
    if (ownedByOther) {
      throw new BadRequestException('Bu görev başka bir kullanıcıya ait.');
    }

    return this.prisma.userQuest.create({
      data: {
        userId,
        questId,
        status: 'ACTIVE'
      },
      include: { quest: true }
    });
  }

  // Görevi tamamlar ve ödülü verir (Sadece READY statüsündeyse alınabilir)
  async completeQuest(userId: string, userQuestId: string) {
    const userQuest = await this.prisma.userQuest.findFirst({
      where: { id: userQuestId, userId, status: 'READY' },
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
        completedAt: new Date()
      }
    });
    if (count === 0) {
      throw new BadRequestException('Ödülü alınabilecek hazır bir görev bulunamadı.');
    }
    const updatedUserQuest = { ...userQuest, status: 'COMPLETED' };

    // 2. Kullanıcıya ödül coin ve XP ver (level XP ile birlikte güncellenir)
    await this.prisma.user.update({
      where: { id: userId },
      data: { coinBalance: { increment: userQuest.quest.coinReward } }
    });
    await addXp(this.prisma, userId, userQuest.quest.xpReward);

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

    return updatedUserQuest;
  }

  // Yeni girilen verilerle görevlerin tamamlanıp tamamlanmadığını kontrol eder
  async evaluateActiveQuests(userId: string, date: Date) {
    const activeQuests = await this.prisma.userQuest.findMany({
      where: { userId, status: 'ACTIVE' },
      include: { quest: { include: { rewardItem: true } } }
    });

    if (activeQuests.length === 0) return;

    for (const uq of activeQuests) {
      const q = uq.quest;
      let completed = false;
      let totalValue = 0;

      if (q.type === 'WEEKLY' || q.type === 'MONTHLY') {
        // Haftalık ve Aylık görevler için başlangıç tarihinden bugüne kadarki tüm kayıtları topla
        const entries = await this.prisma.trackingEntry.findMany({
          where: { 
            userId, 
            date: { gte: uq.assignedAt, lte: date } 
          }
        });

        if (q.statType === 'LEGS') {
          totalValue = entries.filter(e => e.type === 'steps').reduce((sum, e) => sum + e.value, 0);
        } else if (q.statType === 'BRAIN') {
          totalValue = entries.filter(e => e.type === 'focus').reduce((sum, e) => sum + e.value, 0);
        } else if (q.statType === 'ENERGY') {
          totalValue = entries.filter(e => e.type === 'sleep').reduce((sum, e) => sum + e.value, 0);
        } else if (q.statType === 'EYES') {
          totalValue = entries.filter(e => e.type === 'screenTime').reduce((sum, e) => sum + e.value, 0);
        }
      } else {
        // Günlük veya diğer görevler için sadece bugünün kaydına bak
        const todayEntries = await this.prisma.trackingEntry.findMany({
          where: { userId, date }
        });

        if (q.statType === 'LEGS') {
          totalValue = todayEntries.find(e => e.type === 'steps')?.value || 0;
        } else if (q.statType === 'BRAIN') {
          totalValue = todayEntries.find(e => e.type === 'focus')?.value || 0;
        } else if (q.statType === 'ENERGY') {
          totalValue = todayEntries.find(e => e.type === 'sleep')?.value || 0;
        } else if (q.statType === 'EYES') {
          totalValue = todayEntries.find(e => e.type === 'screenTime')?.value || 0;
        }
      }

      // 0 Girildiğinde (veya girilmediğinde) görev tamamlanmasın. 
      // Ancak EYES (Ekran süresi) görevlerinde amaç belli bir saatin altında tutmak olduğu için 
      // veri gerçekten girilmişse ve targetValue'dan küçükse tamamlanır.
      if (q.statType === 'EYES') {
        if (totalValue > 0 && totalValue <= q.targetValue) {
          completed = true;
        }
      } else {
        if (totalValue > 0 && totalValue >= q.targetValue) {
          completed = true;
        }
      }

      if (completed) {
        await this.prisma.userQuest.update({
          where: { id: uq.id },
          data: { status: 'READY' }
        });
      }
    }
  }
}
