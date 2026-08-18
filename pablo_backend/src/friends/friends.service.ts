import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class FriendsService {
  constructor(private prisma: PrismaService) {}

  async sendRequest(userId: string, targetUsername: string) {
    const targetUser = await this.prisma.user.findUnique({ where: { username: targetUsername } });
    if (!targetUser) throw new BadRequestException('Kullanıcı bulunamadı.');
    
    if (userId === targetUser.id) throw new BadRequestException('Kendinize arkadaşlık isteği gönderemezsiniz.');

    // Daha önceden istek atılmış mı veya zaten arkadaş mı kontrolü
    const existing = await this.prisma.friendship.findFirst({
      where: {
        OR: [
          { userId, friendId: targetUser.id },
          { userId: targetUser.id, friendId: userId }
        ]
      }
    });

    if (existing) {
      if (existing.status === 'ACCEPTED') throw new BadRequestException('Bu kişiyle zaten arkadaşsınız.');
      throw new BadRequestException('Bekleyen bir arkadaşlık isteği zaten mevcut.');
    }

    return this.prisma.friendship.create({
      data: {
        userId,
        friendId: targetUser.id,
        status: 'PENDING',
      }
    });
  }

  async acceptRequest(userId: string, friendshipId: string) {
    const friendship = await this.prisma.friendship.findUnique({ where: { id: friendshipId } });
    if (!friendship) throw new BadRequestException('İstek bulunamadı.');

    if (friendship.friendId !== userId) {
      throw new BadRequestException('Bu isteği kabul etme yetkiniz yok.');
    }

    return this.prisma.friendship.update({
      where: { id: friendshipId },
      data: { status: 'ACCEPTED' }
    });
  }

  async getFriends(userId: string) {
    // Sadece durumu ACCEPTED olan ve benim içinde bulunduğum (ister gönderen ister alan olayım) bağlantıları getir
    const friendships = await this.prisma.friendship.findMany({
      where: {
        OR: [{ userId }, { friendId: userId }],
        status: 'ACCEPTED'
      },
      include: {
        user: { select: { id: true, username: true } },
        friend: { select: { id: true, username: true } },
      }
    });

    // Sadece karşı tarafın verisini filtreleyip döndür
    return friendships.map(f => {
      const isMeRequester = f.userId === userId;
      return isMeRequester ? f.friend : f.user;
    });
  }
  
  async getPendingRequests(userId: string) {
    return this.prisma.friendship.findMany({
      where: { friendId: userId, status: 'PENDING' },
      include: { user: { select: { id: true, username: true } } }
    });
  }
}
