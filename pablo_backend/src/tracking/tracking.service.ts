import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Cron, CronExpression } from '@nestjs/schedule';
import { QuestsService } from '../quests/quests.service';
import { AchievementsService } from './achievements.service';

@Injectable()
export class TrackingService {
  private readonly logger = new Logger(TrackingService.name);

  constructor(
    private prisma: PrismaService,
    private questsService: QuestsService,
    private achievementsService: AchievementsService
  ) {}

  calculateXp(type: string, value: number): number {
    let xp = 0;
    if (type === 'steps') {
      xp = (value / 12000) * 500;
    } else if (type === 'focus') {
      xp = (value / 120) * 500;
    } else if (type === 'sleep') {
      xp = (Math.min(value, 9) / 8) * 500;
    } else if (type === 'screenTime') {
      xp = Math.max(0, ((8 - value) / 8) * 500);
    }
    return xp;
  }

  async saveEntry(userId: string, type: string, value: number, dateStr: string) {
    const date = new Date(dateStr);
    date.setHours(0, 0, 0, 0); // Sadece gün bazında tutmak için saatleri sıfırlıyoruz

    // 1. Önceki kaydı bul (varsa)
    const existingEntry = await this.prisma.trackingEntry.findUnique({
      where: {
        userId_type_date: { userId, type, date },
      },
    });

    // 2. XP farkını hesapla
    const oldXp = existingEntry ? this.calculateXp(type, existingEntry.value) : 0;
    const newXp = this.calculateXp(type, value);
    const xpDiff = newXp - oldXp;

    // 3. Veriyi upsert et
    const entry = await this.prisma.trackingEntry.upsert({
      where: { userId_type_date: { userId, type, date } },
      update: { value },
      create: { userId, type, value, date },
    });

    // 4. Kullanıcının XP'sini ve gerekirse Level'ını güncelle
    if (xpDiff !== 0) {
      const user = await this.prisma.user.findUnique({ where: { id: userId } });
      if (user) {
        const updatedXp = Math.max(0, user.totalXp + xpDiff);
        const newLevel = Math.floor(updatedXp / 5000) + 1; // Her 5000 XP'de 1 level

        await this.prisma.user.update({
          where: { id: userId },
          data: {
            totalXp: updatedXp,
            level: newLevel,
          },
        });
      }
    }
    
    // 5. Görevleri (Quests) otomatik kontrol et ve tamamlananları bitir
    await this.questsService.evaluateActiveQuests(userId, new Date(date));

    return entry;
  }

  async getCharacterStats(userId: string) {
    return this.prisma.characterStat.findMany({
      where: { userId },
    });
  }

  async getUserProfile(userId: string) {
    const stats = await this.getCharacterStats(userId);
    const badges = await this.prisma.userBadge.findMany({ where: { userId }, orderBy: { earnedAt: 'desc' } });
    const personalBests = await this.prisma.personalBest.findMany({ where: { userId } });
    
    // Mağazadan alınan eşyalar (Kuşanılan ve Sahip olunanlar)
    const inventory = await this.prisma.userInventory.findMany({
      where: { userId },
      include: { item: true },
      orderBy: { purchasedAt: 'desc' }
    });
    
    return {
      stats,
      badges,
      personalBests,
      inventory
    };
  }

  async getTodayEntries(userId: string, dateStr?: string) {
    let targetDate = new Date();
    if (dateStr) {
      targetDate = new Date(dateStr);
    }
    targetDate.setHours(0, 0, 0, 0);

    return this.prisma.trackingEntry.findMany({
      where: {
        userId,
        date: targetDate,
      },
    });
  }

  // Cron Job: Her gece 00:00'da çalışır
  @Cron(CronExpression.EVERY_DAY_AT_MIDNIGHT)
  async calculateDailyCharacterLevels(currentDate?: string) {
    this.logger.debug('Karakter statü güncellemesi başladı...');
    
    const users = await this.prisma.user.findMany();

    const trackTypes = [
      { trackingType: 'steps', statType: 'legs' },
      { trackingType: 'sleep', statType: 'energy' },
      { trackingType: 'screenTime', statType: 'eyes' },
      { trackingType: 'focus', statType: 'brain' },
    ];

    for (const user of users) {
      let today = new Date();
      if (currentDate) {
        today = new Date(currentDate);
      }
      
      const sevenDaysAgo = new Date(today);
      sevenDaysAgo.setDate(sevenDaysAgo.getDate() - 7);

      for (const t of trackTypes) {
        const entries = await this.prisma.trackingEntry.findMany({
          where: {
            userId: user.id,
            type: t.trackingType,
            date: { 
              gte: sevenDaysAgo,
              lte: today
            }
          }
        });

        // Ortalama hesapla (Daima 7'ye bölüyoruz ki eksik günler '0' kabul edilsin ve FOMO çalışsın)
        const totalValue = entries.reduce((sum, entry) => sum + entry.value, 0);
        const avg = totalValue / 7;

        // Karakter Seviye (Level) Hedef Algoritması (5 Seviye)
        let targetLevel = 1;
        
        if (t.trackingType === 'steps') {
          if (avg >= 12000) targetLevel = 5;
          else if (avg >= 9000) targetLevel = 4;
          else if (avg >= 6000) targetLevel = 3;
          else if (avg >= 3000) targetLevel = 2;
          else targetLevel = 1;
        } else if (t.trackingType === 'sleep') {
          // Saat cinsinden uyku
          if (avg >= 8) targetLevel = 5;
          else if (avg >= 7) targetLevel = 4;
          else if (avg >= 6) targetLevel = 3;
          else if (avg >= 5) targetLevel = 2;
          else targetLevel = 1;
        } else if (t.trackingType === 'screenTime') {
          // Ekran süresi ters orantılı (Saat cinsinden). 
          if (entries.length === 0) targetLevel = 1; 
          else if (avg <= 2) targetLevel = 5;
          else if (avg <= 4) targetLevel = 4;
          else if (avg <= 6) targetLevel = 3;
          else if (avg <= 8) targetLevel = 2;
          else targetLevel = 1;
        } else if (t.trackingType === 'focus') {
          // Dakika cinsinden odaklanma (ders/iş)
          if (avg >= 120) targetLevel = 5;
          else if (avg >= 90) targetLevel = 4;
          else if (avg >= 60) targetLevel = 3;
          else if (avg >= 30) targetLevel = 2;
          else targetLevel = 1;
        }

        // Kullanıcının şu anki seviyesini al
        const currentStat = await this.prisma.characterStat.findUnique({
          where: { userId_statType: { userId: user.id, statType: t.statType } }
        });

        let newLevel = targetLevel;
        if (currentStat) {
          const currentLevel = currentStat.level;
          // Seviye atlama (Level Up): Günde en fazla 1 seviye atlayabilsin ki birden 5 olmasın (İsteğe bağlı)
          // Seviye düşme (Level Down): Düşüşü de yumuşat, her gün en fazla 1 seviye ceza kes (FOMO).
          if (targetLevel > currentLevel) {
            newLevel = currentLevel + 1; // Yavaş yükseliş (Her gün 1 level)
          } else if (targetLevel < currentLevel) {
            newLevel = currentLevel - 1; // Yavaş düşüş (Her gün 1 level)
          } else {
            newLevel = currentLevel;
          }
        }

        // Statüyü veritabanında güncelle
        await this.prisma.characterStat.upsert({
          where: {
            userId_statType: { userId: user.id, statType: t.statType }
          },
          update: {
            rollingAvg7d: avg,
            level: newLevel,
          },
          create: {
            userId: user.id,
            statType: t.statType,
            rollingAvg7d: avg,
            level: newLevel,
          }
        });
      }

      // Kullanıcının başarımlarını (Badges) ve rekorlarını değerlendir
      await this.achievementsService.evaluateUserAchievements(user.id);
    }
    
    this.logger.debug('Karakter statü güncellemesi bitti.');
  }
}
