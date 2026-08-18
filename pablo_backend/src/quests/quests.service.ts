import { Injectable, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { UserQuest, Quest, StoreItem } from '@prisma/client';
import { DailyQuestGenerator } from './generators/daily-quest.generator';
import { RecoveryQuestGenerator } from './generators/recovery-quest.generator';
import { IQuestGenerator } from './generators/quest-generator.interface';

@Injectable()
export class QuestsService {
  private generators: IQuestGenerator[];

  constructor(
    private prisma: PrismaService,
    private dailyGen: DailyQuestGenerator,
    private recoveryGen: RecoveryQuestGenerator,
  ) {
    this.generators = [dailyGen, recoveryGen];
  }

  // Kullanıcı için görevleri üretir (Generate)
  async generateQuestsForUser(userId: string): Promise<void> {
    // 1. Önce eski (tamamlanmamış) görevleri temizle (Gün geçince veya yenile'ye basınca sıfırlansın)
    await this.prisma.userQuest.deleteMany({
      where: {
        userId,
        status: { in: ['ACTIVE', 'READY'] }
      }
    });

    const stats = await this.prisma.characterStat.findMany({ where: { userId } });
    
    // Son 7 günün girişlerini alıyoruz
    const sevenDaysAgo = new Date();
    sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);
    const recentEntries = await this.prisma.trackingEntry.findMany({
      where: { userId, date: { gte: sevenDaysAgo } }
    });

    const newQuestsData = [];
    for (const gen of this.generators) {
      const generated = gen.generate(stats, recentEntries);
      newQuestsData.push(...generated);
    }

    // 2. Rastgele bir göreve (eğer zorluğu >= 2 ise veya ilk göreve) rozet ekle
    const titles = await this.prisma.storeItem.findMany({ where: { category: 'title' } });
    const randomTitle = titles.length > 0 ? titles[Math.floor(Math.random() * titles.length)] : null;
    let badgeGiven = false;

    // 3. Veritabanında Quest'leri oluştur ve kullanıcıya ata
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
      // Otomatik olarak kullanıcıya ata
      await this.prisma.userQuest.create({
        data: {
          userId,
          questId: createdQuest.id,
          status: 'ACTIVE'
        }
      });
    }
  }

  // Henüz alınmamış veya tamamlanmış görevleri (havuzu) getirir
  async getAvailableQuests(userId: string) {
    // Sadece aktif olarak alınmamış görevleri getir
    return this.prisma.quest.findMany({
      where: {
        userQuests: {
          none: {
            userId,
            status: 'ACTIVE'
          }
        }
      }
    });
  }

  // Kullanıcının üstlendiği görevleri getirir
  async getMyQuests(userId: string, autoGenerate: boolean = true): Promise<(UserQuest & { quest: Quest & { rewardItem: StoreItem | null } })[]> {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    const quests = await this.prisma.userQuest.findMany({
      where: { 
        userId,
        OR: [
          { 
            status: { in: ['ACTIVE', 'READY'] },
            assignedAt: { gte: today } // Eski (dünden kalan) aktif/hazır görevleri gösterme
          },
          { completedAt: { gte: today } } // Dünden kalan tamamlanmış görevler gözükmez
        ]
      },
      include: { 
        quest: {
          include: { rewardItem: true }
        } 
      },
      orderBy: { assignedAt: 'desc' }
    });

    // Eğer hiç aktif görevi yoksa, otomatik yeni gün görevlerini üret
    if (autoGenerate) {
      const hasActive = quests.some(q => q.status === 'ACTIVE' || q.status === 'READY');
      if (!hasActive) {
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

    // 1. Görevi tamamlandı olarak işaretle
    const updatedUserQuest = await this.prisma.userQuest.update({
      where: { id: userQuestId },
      data: {
        status: 'COMPLETED',
        completedAt: new Date()
      }
    });

    // 2. Kullanıcıya ödül coin ve XP ver
    await this.prisma.user.update({
      where: { id: userId },
      data: {
        coinBalance: {
          increment: userQuest.quest.coinReward
        },
        totalXp: {
          increment: userQuest.quest.xpReward
        }
      }
    });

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

    // Kullanıcının ilgili gündeki verilerini al
    const todayEntries = await this.prisma.trackingEntry.findMany({
      where: { userId, date }
    });

    for (const uq of activeQuests) {
      const q = uq.quest;
      let completed = false;

      if (q.statType === 'LEGS') {
        const steps = todayEntries.find(e => e.type === 'steps')?.value || 0;
        if (steps >= q.targetValue) completed = true;
      } else if (q.statType === 'BRAIN') {
        const focus = todayEntries.find(e => e.type === 'focus')?.value || 0;
        if (focus >= q.targetValue) completed = true;
      } else if (q.statType === 'ENERGY') {
        const sleep = todayEntries.find(e => e.type === 'sleep')?.value || 0;
        if (sleep >= q.targetValue) completed = true;
      } else if (q.statType === 'EYES') {
        const screen = todayEntries.find(e => e.type === 'screenTime')?.value || 0;
        // Göz için ekran süresi girilmişse ve hedeften küçük eşitse
        if (screen > 0 && screen <= q.targetValue) completed = true;
      }

      if (completed) {
        // Hedefe ulaşıldı ama ödül manuel alınacak, o yüzden READY yapıyoruz.
        await this.prisma.userQuest.update({
          where: { id: uq.id },
          data: { status: 'READY' }
        });
      }
    }
  }
}
