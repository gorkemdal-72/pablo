import { Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class LeaderboardService {
  constructor(private prisma: PrismaService) {}

  // En yüksek seviyeli karakterlere göre (Bacak gelişimi) Top 100 sıralaması
  async getGlobalLeaderboard() {
    return this.prisma.characterStat.findMany({
      where: { statType: 'legs' },
      orderBy: { level: 'desc' },
      take: 100,
      include: {
        user: { select: { username: true } }
      }
    });
  }
}
