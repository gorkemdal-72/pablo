import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class ClansService {
  constructor(private prisma: PrismaService) {}

  async createClan(userId: string, name: string, description: string) {
    const existing = await this.prisma.clan.findUnique({ where: { name } });
    if (existing) {
      throw new BadRequestException('Bu klan adı zaten alınmış.');
    }

    // Klanı ve kurucuyu (ADMIN) tek bir işlemde oluşturur
    return this.prisma.clan.create({
      data: {
        name,
        description,
        members: {
          create: {
            userId,
            role: 'ADMIN',
          }
        }
      }
    });
  }

  async joinClan(userId: string, clanId: string) {
    const clan = await this.prisma.clan.findUnique({
      where: { id: clanId },
      include: { members: true },
    });

    if (!clan) throw new BadRequestException('Klan bulunamadı.');
    
    // Maksimum üye limiti kontrolü (50)
    if (clan.members.length >= 50) {
      throw new BadRequestException('Bu klan tamamen dolu (Maksimum 50 üye).');
    }

    const alreadyMember = clan.members.find(m => m.userId === userId);
    if (alreadyMember) {
      throw new BadRequestException('Zaten bu klanın üyesisiniz.');
    }

    return this.prisma.clanMember.create({
      data: {
        clanId,
        userId,
        role: 'MEMBER',
      }
    });
  }

  async getClan(clanId: string) {
    return this.prisma.clan.findUnique({
      where: { id: clanId },
      include: {
        members: {
          include: {
            user: {
              select: { id: true, username: true }
            }
          }
        }
      }
    });
  }

  async getMyClan(userId: string) {
    const member = await this.prisma.clanMember.findFirst({
      where: { userId },
      include: {
        clan: {
          include: {
            members: {
              include: { user: { select: { id: true, username: true } } }
            }
          }
        }
      }
    });
    return member ? member.clan : null;
  }
}
