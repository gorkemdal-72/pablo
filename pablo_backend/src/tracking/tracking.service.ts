import { BadRequestException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Cron, CronExpression } from '@nestjs/schedule';
import { QuestsService } from '../quests/quests.service';
import { AchievementsService } from './achievements.service';
import { SaveEntryDto } from './dto/save-entry.dto';
import { addXp, calculateXp } from './xp';
import { computeMood } from './mood';
import { addDays, DAY_MS, parseDay, startOfDay, toDayStr, virtualNow } from './days';
import { DIFFICULTY_RULES, isSick, resolveDifficulty } from './difficulty';
import { loadTrackerStates } from './goals';
import { statLevel, TRACKERS } from './trackers';

@Injectable()
export class TrackingService {
  private readonly logger = new Logger(TrackingService.name);

  constructor(
    private prisma: PrismaService,
    private questsService: QuestsService,
    private achievementsService: AchievementsService
  ) {}

  async saveEntry(userId: string, { type, value, date: dateStr, source }: SaveEntryDto) {
    const { maxValue, sensorOnly, label } = TRACKERS[type];
    if (value > maxValue) {
      throw new BadRequestException(`${label} için en fazla ${maxValue} girilebilir.`);
    }

    const date = parseDay(dateStr);

    // Geliştirmede "Gün Atlat" ve emülatörde elle giriş çalışsın diye bu kurallar sadece production'da
    if (process.env.NODE_ENV === 'production') {
      if (sensorOnly && source !== 'sensor') {
        throw new BadRequestException(`${label} sadece telefon sensöründen alınabilir.`);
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
    await this.questsService.evaluateActiveQuests(userId);

    return entry;
  }

  async getCharacterStats(userId: string) {
    return this.prisma.characterStat.findMany({
      where: { userId },
    });
  }

  // dateStr: debug'daki "Gün Atlat" için ruh halinin hangi güne bakacağı
  async getUserProfile(userId: string, isOwnProfile: boolean = true, dateStr?: string) {
    const found = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true, username: true, email: true, createdAt: true, isPrivate: true, level: true,
        difficulty: true, difficultySince: true, nextDifficulty: true, nextDifficultyFrom: true
      }
    });
    if (!found) throw new NotFoundException('Kullanıcı bulunamadı.');
    const { difficulty, difficultySince, nextDifficulty, nextDifficultyFrom, ...user } = found;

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
    const now = virtualNow(dateStr);
    const active = resolveDifficulty({ difficulty, difficultySince, nextDifficulty, nextDifficultyFrom }, now);
    const states = await loadTrackerStates(this.prisma, userId, now, active.mode);
    const enabled = states.filter(s => s.isEnabled).map(s => s.type);
    const mood = computeMood(
      Object.fromEntries(todayEntries.filter(e => enabled.includes(e.type)).map(e => [e.type, e.value])),
      now.getHours(),
      { sick: isSick(active, states, now), tracksSteps: enabled.includes('steps') },
    );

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
      const total = Math.min(TRACKERS.focus.maxValue, (existing?.value ?? 0) + minutes);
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
    // Bugün yeni başladı, veri yok: tamamlanmış son 7 güne bakılır
    const today = startOfDay(currentDate ? new Date(currentDate) : new Date());
    const sevenDaysAgo = addDays(today, -7);

    for (const user of users) {
      const { mode } = resolveDifficulty(user, today);
      const states = await loadTrackerStates(this.prisma, user.id, today, mode);
      const enabled = states.filter(s => s.isEnabled); // Kapalı takibin statı donar

      // Kullanıcının kayıt olduğu günden bugüne geçen gün sayısı (en fazla 7)
      const daysSinceRegistration = Math.round((today.getTime() - startOfDay(user.createdAt).getTime()) / DAY_MS);

      for (const { type } of enabled) {
        const { statType, lowerIsBetter } = TRACKERS[type];
        const { _sum, _count } = await this.prisma.trackingEntry.aggregate({
          where: { userId: user.id, type, date: { gte: sevenDaysAgo, lt: today } },
          _sum: { value: true },
          _count: true,
        });

        // Verisiz gün 0 sayılır; az olanın iyi olduğu türde bu ödül olurdu, orada sadece verili günlere bölünür.
        // Yeni kullanıcının kayıttan önceki günleri de gelebilir, bölen veri sayısından az olamaz.
        const divisor = Math.min(7, Math.max(1, daysSinceRegistration, _count));
        const avg = (_sum.value ?? 0) / (lowerIsBetter ? Math.max(1, _count) : divisor);
        const targetLevel = lowerIsBetter && _count === 0 ? 1 : statLevel(type, avg);

        const currentStat = await this.prisma.characterStat.findUnique({
          where: { userId_statType: { userId: user.id, statType } }
        });

        // Seviye atlama: günde en fazla 1. Düşme: zorluk moduna göre (Kolay'da hiç düşmez).
        let newLevel = targetLevel;
        if (currentStat) {
          const lowest = currentStat.level - DIFFICULTY_RULES[mode].maxDrop;
          newLevel = Math.max(lowest, Math.min(currentStat.level + 1, targetLevel));
        }

        // Statüyü veritabanında güncelle
        await this.prisma.characterStat.upsert({
          where: { userId_statType: { userId: user.id, statType } },
          update: { rollingAvg7d: avg, level: newLevel },
          create: { userId: user.id, statType, rollingAvg7d: avg, level: newLevel },
        });
      }

      // Kullanıcının başarımlarını (Badges) ve rekorlarını değerlendir
      await this.achievementsService.evaluateUserAchievements(user.id, enabled.map(s => TRACKERS[s.type].statType));
    }

    this.logger.debug('Karakter statü güncellemesi bitti.');
  }
}
