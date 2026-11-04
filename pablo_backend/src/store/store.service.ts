import { Injectable, BadRequestException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class StoreService {
  constructor(private prisma: PrismaService) {}

  async getStoreItems() {
    return this.prisma.storeItem.findMany({
      orderBy: { price: 'asc' }
    });
  }

  async getInventory(userId: string) {
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    const inventory = await this.prisma.userInventory.findMany({
      where: { userId },
      include: { item: true }
    });

    return {
      coinBalance: user?.coinBalance || 0,
      totalXp: user?.totalXp || 0,
      level: user?.level || 1,
      inventory
    };
  }

  async buyItem(userId: string, itemId: string) {
    return this.prisma.$transaction(async (tx) => {
      const item = await tx.storeItem.findUnique({ where: { id: itemId } });
      if (!item) throw new BadRequestException('Böyle bir eşya bulunamadı.');

      const user = await tx.user.findUnique({ where: { id: userId } });
      if (!user) throw new BadRequestException('Kullanıcı bulunamadı.');

      if (user.coinBalance < item.price) {
        throw new BadRequestException('Yetersiz PabloCoin bakiyesi! Görev yaparak kazanabilirsin.');
      }

      const existing = await tx.userInventory.findUnique({
        where: { userId_itemId: { userId, itemId } }
      });
      if (existing) {
        throw new BadRequestException('Bu eşyayı zaten satın aldınız!');
      }

      // Parayı düşür
      await tx.user.update({
        where: { id: userId },
        data: { coinBalance: { decrement: item.price } }
      });

      // Envantere ekle
      return tx.userInventory.create({
        data: { userId, itemId, isEquipped: false },
        include: { item: true }
      });
    });
  }

  async equipItem(userId: string, itemId: string) {
    // 1. Kullanıcının çantada bu eşyaya sahip olduğunu doğrula
    const inventoryItem = await this.prisma.userInventory.findUnique({
      where: { userId_itemId: { userId, itemId } },
      include: { item: true }
    });

    if (!inventoryItem) {
      throw new BadRequestException('Bu eşyaya sahip değilsiniz.');
    }

    // 2. Aynı kategorideki diğer eşyaları çıkart (isEquipped: false)
    const category = inventoryItem.item.category;
    
    // Tüm kullanıcının inventory'sini çek, item'ları include et
    const userItems = await this.prisma.userInventory.findMany({
      where: { userId, isEquipped: true },
      include: { item: true }
    });

    for (const ui of userItems) {
      if (ui.item.category === category && ui.itemId !== itemId) {
        await this.prisma.userInventory.update({
          where: { id: ui.id },
          data: { isEquipped: false }
        });
      }
    }

    // 3. İstenilen eşyayı kuşan (veya kuşanmayı iptal et, toggle)
    const newEquippedState = !inventoryItem.isEquipped;
    return this.prisma.userInventory.update({
      where: { id: inventoryItem.id },
      data: { isEquipped: newEquippedState },
      include: { item: true }
    });
  }
}
