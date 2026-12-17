import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { addDays, startOfDay, virtualNow } from './days';
import { isSick, resolveDifficulty } from './difficulty';
import { loadTrackerStates } from './goals';
import { TRACKERS } from './trackers';
import { UpdateTrackerDto } from './dto/update-tracker.dto';

@Injectable()
export class TrackerSettingsService {
  constructor(private prisma: PrismaService) {}

  // Zorluk modu + takiplerin ayarları ve bugünkü hedefleri
  async getSettings(userId: string, dateStr?: string) {
    const now = virtualNow(dateStr);
    const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
    const difficulty = resolveDifficulty(user, now);
    const states = await loadTrackerStates(this.prisma, userId, now, difficulty.mode);

    return {
      difficulty: difficulty.mode,
      nextDifficulty: user.nextDifficulty !== difficulty.mode ? user.nextDifficulty : null,
      isSick: isSick(difficulty, states, now),
      trackers: states.map(s => ({
        type: s.type,
        isEnabled: s.isEnabled,
        autoGoal: s.autoGoal,
        manualGoal: s.manualGoal,
        goal: s.goal,
        minGoal: TRACKERS[s.type].goal.min,
        maxGoal: TRACKERS[s.type].goal.max,
      })),
    };
  }

  async updateTracker(userId: string, type: string, { isEnabled, dailyGoal }: UpdateTrackerDto) {
    if (!Object.keys(TRACKERS).includes(type)) throw new NotFoundException('Geçersiz takip türü.');
    const { goal, enabledByDefault } = TRACKERS[type];

    if (dailyGoal != null && (dailyGoal < goal.min || dailyGoal > goal.max)) {
      throw new BadRequestException(`Hedef ${goal.min} ile ${goal.max} arasında olmalı.`);
    }
    if (isEnabled === false) {
      const { trackers } = await this.getSettings(userId);
      if (!trackers.some(t => t.isEnabled && t.type !== type)) {
        throw new BadRequestException('En az bir takip açık kalmalı.');
      }
    }

    // undefined alanlara dokunmaz; dailyGoal null ise otomatik hedefe döner
    await this.prisma.trackingSetting.upsert({
      where: { userId_type: { userId, type } },
      update: { isEnabled, dailyGoal },
      create: { userId, type, isEnabled: isEnabled ?? enabledByDefault, dailyGoal },
    });
    return this.getSettings(userId);
  }

  // Yeni mod yarından itibaren geçerli: kolay modda yapıp zor ödülü alınamaz, cezadan da kaçılamaz
  async setDifficulty(userId: string, mode: string) {
    const now = new Date();
    const user = await this.prisma.user.findUniqueOrThrow({ where: { id: userId } });
    const current = resolveDifficulty(user, now);
    const isSame = mode === current.mode;

    await this.prisma.user.update({
      where: { id: userId },
      data: {
        difficulty: current.mode,
        difficultySince: current.since,
        nextDifficulty: isSame ? null : mode,
        nextDifficultyFrom: isSame ? null : addDays(startOfDay(now), 1),
      },
    });
    return this.getSettings(userId);
  }
}
