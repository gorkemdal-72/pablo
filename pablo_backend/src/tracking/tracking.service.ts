import { BadRequestException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Cron, CronExpression } from '@nestjs/schedule';
import { QuestsService } from '../quests/quests.service';
import { AchievementsService } from './achievements.service';
import { SaveEntryDto } from './dto/save-entry.dto';
import { addXp, calculateXp } from './xp';
import { computeMood } from './mood';

const DAY_MS = 24 * 60 * 60 * 1000;

// Gerçekçi üst sınırlar (adım/gün, dk, saat, saat)
const MAX_VALUE: Record<string, number> = { steps: 60000, focus: 480, sleep: 14, screenTime: 24 };

// Bunlar liderlik tablosunu etkilediği için elle girilemez
const SENSOR_ONLY = ['steps', 'screenTime'];

// "YYYY-MM-DD..." -> o takvim gününün 00:00'ı (sunucu saatinde, diğer sorgularla aynı)
function parseDay(dateStr: string): Date {
  const [y, m, d] = dateStr.slice(0, 10).split('-').map(Number);
  return new Date(y, m - 1, d);
}

// Date -> "YYYY-MM-DD" (sunucu saatinde)
function toDayStr(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}

@Injectable()
export class TrackingService {
  private readonly logger = new Logger(TrackingService.name);

  constructor(
    private prisma: PrismaService,
    private questsService: QuestsService,
    private achievementsService: AchievementsService
  ) {}

  async saveEntry(userId: string, { type, value, date: dateStr, source }: SaveEntryDto) {
    if (value > MAX_VALUE[type]) {
      throw new BadRequestException(`${type} için en fazla ${MAX_VALUE[type]} girilebilir.`);
    }

    const date = parseDay(dateStr);

    // Geliştirmede "Gün Atlat" ve emülatörde elle giriş çalışsın diye bu kurallar sadece production'da
    if (process.env.NODE_ENV === 'production') {
      if (SENSOR_ONLY.includes(type) && source !== 'sensor') {
        throw new BadRequestException('Adım ve ekran süresi sadece telefon sensöründen alınabilir.');
      }
      // shortcut: kullanıcının saat dilimi bilinmiyor, -2/+1 gün tolerans; User'a timezone eklenince daralt
      const today = new Date();
      today.setHours(0, 0, 0, 0);
      const dayDiff = Math.round((date.getTime() - today.getTime()) / DAY_MS);
      if (dayDiff < -2 || dayDiff > 1) {
        throw new BadRequestException('Sadece bugün ve dün için veri girilebilir.');
      }
    }

    // 1. Önceki kaydı bul (varsa)
    const existingEntry = await this.prisma.trackingEntry.findUnique({
      where: {
        userId_type_date: { userId, type, date },
      },
    });

    if (existingEntry?.source === 'sensor' && source === 'manual') {
      throw new BadRequestException('Bu veri telefondan otomatik alındı, elle değiştirilemez.');
    }

    // 2. XP farkını hesapla
    const oldXp = existingEntry ? calculateXp(type, existingEntry.value) : 0;
    const xpDiff = calculateXp(type, value) - oldXp;

    // 3. Veriyi upsert et
    const entry = await this.prisma.trackingEntry.upsert({
      where: { userId_type_date: { userId, type, date } },
      update: { value, source },
      create: { userId, type, value, date, source },
    });

    // 4. Kullanıcının XP'sini ve gerekirse Level'ını güncelle
    if (xpDiff !== 0) await addXp(this.prisma, userId, xpDiff);

    // 5. Görevleri (Quests) otomatik kontrol et ve tamamlananları bitir
    await this.questsService.evaluateActiveQuests(userId, new Date(date));

    return entry;
  }

  async getCharacterStats(userId: string) {
    return this.prisma.characterStat.findMany({
      where: { userId },
    });
  }

  // dateStr: debug'daki "Gün Atlat" için ruh halinin hangi güne bakacağı
  async getUserProfile(userId: string, isOwnProfile: boolean = true, dateStr?: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { id: true, username: true, email: true, createdAt: true, isPrivate: true, level: true }
    });
    if (!user) throw new NotFoundException('Kullanıcı bulunamadı.');

    // Başkasının gizli profiline erişim kısıtlaması
    if (!isOwnProfile && user.isPrivate) {
      return {
        user: { id: user.id, username: user.username, level: user.level, isPrivate: true },
        stats: [],
        badges: [],
        personalBests: [],
        inventory: [],
        message: 'Bu kullanıcının profili gizlidir.'
      };
    }
    
    const stats = await this.getCharacterStats(userId);
    const badges = await this.prisma.userBadge.findMany({ where: { userId }, orderBy: { earnedAt: 'desc' } });
    const personalBests = await this.prisma.personalBest.findMany({ where: { userId } });
    
    // Mağazadan alınan eşyalar (Kuşanılan ve Sahip olunanlar)
    const inventory = await this.prisma.userInventory.findMany({
      where: { userId },
      include: { item: true },
      orderBy: { purchasedAt: 'desc' }
    });

    // Başkasının profili ise email'i gizle
    const safeUser = isOwnProfile ? user : { id: user.id, username: user.username, level: user.level, createdAt: user.createdAt, isPrivate: user.isPrivate };

    const todayEntries = await this.getTodayEntries(userId, dateStr);
    const mood = computeMood(Object.fromEntries(todayEntries.map(e => [e.type, e.value])), new Date().getHours());

    return {
      user: safeUser,
      stats,
      badges,
      personalBests,
      inventory,
      mood
    };
  }

  // ================= ODAK SEANSLARI =================
  // Süreyi istemci değil sunucu ölçer: başlangıç zamanı sunucuda tutulur

  async startFocus(userId: string, plannedMinutes: number) {
    // Yarım kalmış eski seans varsa süre vermeden kapat
    await this.prisma.focusSession.updateMany({
      where: { userId, finishedAt: null },
      data: { finishedAt: new Date(), minutes: 0 },
    });
    return this.prisma.focusSession.create({ data: { userId, plannedMinutes } });
  }

  async getActiveFocus(userId: string) {
    return this.prisma.focusSession.findFirst({ where: { userId, finishedAt: null } });
  }

  async finishFocus(userId: string, sessionId: string) {
    const session = await this.prisma.focusSession.findFirst({
      where: { id: sessionId, userId, finishedAt: null },
    });
    if (!session) throw new BadRequestException('Aktif odak seansı bulunamadı.');

    const now = new Date();
    // Bitirmeyi unutan kullanıcı planladığından fazla süre kazanmasın
    const minutes = Math.min(session.plannedMinutes, Math.floor((now.getTime() - session.startedAt.getTime()) / 60000));

    // finishedAt şartı: çift tıklamada süre iki kez eklenmesin
    const { count } = await this.prisma.focusSession.updateMany({
      where: { id: sessionId, finishedAt: null },
      data: { finishedAt: now, minutes },
    });
    if (count === 0) throw new BadRequestException('Aktif odak seansı bulunamadı.');

    if (minutes > 0) {
      const day = toDayStr(session.startedAt);
      const existing = await this.prisma.trackingEntry.findUnique({
        where: { userId_type_date: { userId, type: 'focus', date: parseDay(day) } },
      });
      const total = Math.min(MAX_VALUE.focus, (existing?.value ?? 0) + minutes);
      // Gün içinde elle giriş de yapıldıysa kayıt "manual" kalır
      const source = existing?.source === 'manual' ? 'manual' : 'timer';
      await this.saveEntry(userId, { type: 'focus', value: total, date: day, source });
    }
    return { minutes };
  }

  async getTodayEntries(userId: string, dateStr?: string) {
    let targetDate = new Date();
    targetDate.setHours(0, 0, 0, 0);
    if (dateStr) {
      targetDate = parseDay(dateStr);
    }

    const entries = await this.prisma.trackingEntry.findMany({
      where: {
        userId,
        date: targetDate,
      },
    });
    // XP'yi istemci tekrar hesaplamasın diye kayıtla birlikte gönder
    return entries.map(e => ({ ...e, xp: calculateXp(e.type, e.value) }));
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

        // Kullanıcının kayıt olduğu tarihten bugüne geçen gün sayısı (en fazla 7)
        const msSinceRegistration = today.getTime() - user.createdAt.getTime();
        const daysSinceRegistration = Math.max(1, Math.ceil(msSinceRegistration / (1000 * 60 * 60 * 24)));
        const divisor = Math.min(7, daysSinceRegistration);

        // Ortalama hesapla (Kayıt olalı 7 günden az olduysa geçen gün sayısına böl, yoksa 7'ye böl)
        const totalValue = entries.reduce((sum, entry) => sum + entry.value, 0);
        const avg = totalValue / divisor;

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
          // Seviye atlama (Level Up): Günde en fazla 1 seviye atlayabilsin ki birden 5 olmasın
          // Seviye düşme (Level Down): Düşüşü yumuşat, her gün en fazla 1 seviye ceza kes (FOMO).
          if (targetLevel > currentLevel) {
            newLevel = currentLevel + 1; 
          } else if (targetLevel < currentLevel) {
            newLevel = currentLevel - 1; 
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
