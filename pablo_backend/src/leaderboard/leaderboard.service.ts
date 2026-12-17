import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class LeaderboardService {
  constructor(private prisma: PrismaService) {}

  // Bu haftanın (pazartesiden beri) sensör adımlarına göre Top 100. Elle girilen veri ve gizli profiller dahil değil.
  async getGlobalLeaderboard(userId: string) {
    const monday = new Date();
    monday.setHours(0, 0, 0, 0);
    monday.setDate(monday.getDate() - ((monday.getDay() + 6) % 7));

    const rows = await this.prisma.trackingEntry.groupBy({
      by: ['userId'],
      where: {
        type: 'steps',
        source: 'sensor',
        value: { gt: 0 },
        date: { gte: monday },
        user: { isPrivate: false },
      },
      _sum: { value: true },
      orderBy: [{ _sum: { value: 'desc' } }, { userId: 'asc' }],
      take: 100,
    });

    const users = await this.prisma.user.findMany({
      where: { id: { in: rows.map(r => r.userId) } },
      select: { id: true, username: true, level: true },
    });
    const byId = new Map(users.map(u => [u.id, u]));

    return rows.map((r, i) => ({
      rank: i + 1,
      userId: r.userId,
      username: byId.get(r.userId)?.username,
      level: byId.get(r.userId)?.level,
      weeklySteps: r._sum.value ?? 0,
      isMe: r.userId === userId,
    }));
  }
}
