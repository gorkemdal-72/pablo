import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class ClansService {
  constructor(private prisma: PrismaService) {}

  // Veritabanındaki unique kural asıl korumadır; bu kontrol anlaşılır hata mesajı içindir
  private async ensureNoClan(userId: string) {
    const member = await this.prisma.clanMember.findUnique({ where: { userId } });
    if (member) {
      throw new BadRequestException('Zaten bir klandasın, önce ayrılmalısın.');
    }
  }

  async searchClans(search?: string) {
    return this.prisma.clan.findMany({
      where: search ? { name: { contains: search, mode: 'insensitive' } } : {},
      select: { id: true, name: true, description: true, _count: { select: { members: true } } },
      orderBy: { members: { _count: 'desc' } },
      take: 20,
    });
  }

  async leaveClan(userId: string) {
    return this.prisma.$transaction(async tx => {
      const member = await tx.clanMember.findUnique({ where: { userId } });
      if (!member) throw new BadRequestException('Bir klanda değilsin.');

      await tx.clanMember.delete({ where: { id: member.id } });

      const oldest = await tx.clanMember.findFirst({
        where: { clanId: member.clanId },
        orderBy: { joinedAt: 'asc' },
      });
      if (!oldest) {
        // Son üye de çıktı: boş klan adı sonsuza kadar kilitli kalmasın
        await tx.clan.delete({ where: { id: member.clanId } });
      } else if (member.role === 'ADMIN') {
        await tx.clanMember.update({ where: { id: oldest.id }, data: { role: 'ADMIN' } });
      }
      return { success: true };
    });
  }

  async createClan(userId: string, name: string, description?: string) {
    await this.ensureNoClan(userId);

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
    await this.ensureNoClan(userId);

    const clan = await this.prisma.clan.findUnique({
      where: { id: clanId },
      include: { members: true },
    });

    if (!clan) throw new BadRequestException('Klan bulunamadı.');
    
    // Maksimum üye limiti kontrolü (50)
    if (clan.members.length >= 50) {
      throw new BadRequestException('Bu klan tamamen dolu (Maksimum 50 üye).');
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
              include: { user: { select: { id: true, username: true } } },
              orderBy: { joinedAt: 'asc' }
            }
          }
        }
      }
    });
    return member ? member.clan : null;
  }
}
