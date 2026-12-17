import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class AchievementsService {
  private readonly logger = new Logger(AchievementsService.name);

  constructor(private prisma: PrismaService) {}

  // enabledStats: açık takiplerin statları; kapalı takibin donmuş seviyesi rozet kazandırmaz
  async evaluateUserAchievements(userId: string, enabledStats: string[]) {
    const stats = await this.prisma.characterStat.findMany({ where: { userId, statType: { in: enabledStats } } });
    
    for (const stat of stats) {
      await this.evaluatePersonalBests(userId, stat);
      await this.evaluateStatBadges(userId, stat);
    }

    // Denge rozetleri dört temel stata bakar; isteğe bağlı takip açmak bunları zorlaştırmasın
    const core = ['legs', 'energy', 'eyes', 'brain'];
    await this.evaluateConsistencyBadges(userId, stats.filter(s => core.includes(s.statType)));
  }

  private async evaluatePersonalBests(userId: string, stat: any) {
    const pb = await this.prisma.personalBest.findUnique({
      where: { userId_statType: { userId, statType: stat.statType } }
    });

    // Ekran süresi için best value daha DÜŞÜK olandır
    const isEyes = stat.statType === 'eyes';
    const isNewBest = pb 
      ? (isEyes ? stat.rollingAvg7d > 0 && stat.rollingAvg7d < pb.bestValue : stat.rollingAvg7d > pb.bestValue)
      : true;

    if (isNewBest && stat.rollingAvg7d > 0) {
      await this.prisma.personalBest.upsert({
        where: { userId_statType: { userId, statType: stat.statType } },
        update: { bestValue: stat.rollingAvg7d },
        create: { userId, statType: stat.statType, bestValue: stat.rollingAvg7d }
      });
      // Best record badge
      await this.grantBadge(userId, `${stat.statType}_personal_best`);
    }
  }

  private async evaluateStatBadges(userId: string, stat: any) {
    // 7-day average tabanlı rozetler (User isteği bazında)
    if (stat.statType === 'legs') {
      if (stat.rollingAvg7d >= 3000) await this.grantBadge(userId, 'legs_trail_starter');
      if (stat.rollingAvg7d >= 6000) await this.grantBadge(userId, 'legs_path_walker');
      if (stat.rollingAvg7d >= 9000) await this.grantBadge(userId, 'legs_road_runner');
      if (stat.rollingAvg7d >= 12000) await this.grantBadge(userId, 'legs_endurance');
      if (stat.rollingAvg7d >= 15000) await this.grantBadge(userId, 'legs_iron_legs');
    } else if (stat.statType === 'brain') {
      if (stat.rollingAvg7d >= 30) await this.grantBadge(userId, 'brain_focus_seed');
      if (stat.rollingAvg7d >= 60) await this.grantBadge(userId, 'brain_focus_builder');
      if (stat.rollingAvg7d >= 90) await this.grantBadge(userId, 'brain_deep_focus');
      if (stat.rollingAvg7d >= 120) await this.grantBadge(userId, 'brain_mind_forge');
      if (stat.rollingAvg7d >= 180) await this.grantBadge(userId, 'brain_cognitive_master');
    } else if (stat.statType === 'energy') {
      if (stat.rollingAvg7d >= 6) await this.grantBadge(userId, 'energy_resting');
      if (stat.rollingAvg7d >= 7) await this.grantBadge(userId, 'energy_recharged');
      if (stat.rollingAvg7d >= 7.5) await this.grantBadge(userId, 'energy_well_rested');
      if (stat.rollingAvg7d >= 8) await this.grantBadge(userId, 'energy_fully_charged');
      if (stat.rollingAvg7d >= 8.5) await this.grantBadge(userId, 'energy_peak_energy');
    } else if (stat.statType === 'eyes') {
      if (stat.rollingAvg7d > 0 && stat.rollingAvg7d <= 6) await this.grantBadge(userId, 'eyes_screen_aware');
      if (stat.rollingAvg7d > 0 && stat.rollingAvg7d <= 4) await this.grantBadge(userId, 'eyes_digital_balance');
      if (stat.rollingAvg7d > 0 && stat.rollingAvg7d <= 3) await this.grantBadge(userId, 'eyes_screen_control');
      if (stat.rollingAvg7d > 0 && stat.rollingAvg7d <= 2) await this.grantBadge(userId, 'eyes_clear_mind');
      if (stat.rollingAvg7d > 0 && stat.rollingAvg7d <= 1.5) await this.grantBadge(userId, 'eyes_offline_master');
    }
  }

  private async evaluateConsistencyBadges(userId: string, stats: any[]) {
    // Tüm statlar var mı kontrolü
    if (stats.length < 4) return;

    const allLv3Plus = stats.every(s => s.level >= 3);
    const allLv4Plus = stats.every(s => s.level >= 4);
    const allLv5 = stats.every(s => s.level === 5);

    if (allLv3Plus) await this.grantBadge(userId, 'week_of_power');
    if (allLv4Plus) await this.grantBadge(userId, 'fourfold');
    if (allLv5) await this.grantBadge(userId, 'perfect_form');

    // Balanced Week (Maksimum 1 level fark var)
    const levels = stats.map(s => s.level);
    const maxLevel = Math.max(...levels);
    const minLevel = Math.min(...levels);
    if (maxLevel - minLevel <= 1) {
      await this.grantBadge(userId, 'balanced_week');
    }
  }

  private async grantBadge(userId: string, badgeCode: string) {
    try {
      await this.prisma.userBadge.upsert({
        where: { userId_badgeCode: { userId, badgeCode } },
        update: {}, // zaten varsa bişey yapma (unique)
        create: { userId, badgeCode }
      });
    } catch (e) {
      // Zaten varsa (unique constraint hatası vs) görmezden gel
    }
  }
}
