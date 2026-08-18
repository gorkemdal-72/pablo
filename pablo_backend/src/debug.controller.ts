import { Controller, Get } from '@nestjs/common';
import { PrismaService } from './prisma/prisma.service';

@Controller('debug')
export class DebugController {
  constructor(private readonly prisma: PrismaService) {}

  @Get('data')
  async getAllData() {
    const users = await this.prisma.user.findMany({
      include: {
        characterStats: true,
        trackingEntries: true,
        inventory: true,
      }
    });
    return {
      message: "Veritabanının anlık durumu (Prisma Studio yerine buradan görebilirsin)",
      users
    };
  }

  @Get('seed-store')
  async seedStore() {
    await this.prisma.storeItem.deleteMany();
    const storeItems = [
      { name: 'Çaylak Yürüyüşçü', description: 'İsminin altında havalı duracak bir unvan.', category: 'title', price: 50 },
      { name: 'Odaklanma Ustası', description: 'Saatlerce odaklananlara özel unvan.', category: 'title', price: 500 },
      { name: 'Disiplin Tanrısı', description: 'Sadece en iradelilerin takabileceği unvan.', category: 'title', price: 2000 },
      { name: 'Sporcu Bandanası', description: 'Enerjik görünmek için birebir.', category: 'hat', price: 100 },
      { name: 'Korsan Şapkası', description: 'Denizlerin hakimi ol.', category: 'hat', price: 300 },
      { name: 'Kral Tacı', description: 'Sen bir lidersin, bu taç senin.', category: 'hat', price: 1000 },
      { name: 'İnek Gözlüğü', description: 'Çok çalışmaktan gözlerin bozulduysa...', category: 'glasses', price: 150 },
      { name: 'Matrix Gözlüğü', description: 'Sistemin dışına çık!', category: 'glasses', price: 400 },
    ];
    for (const item of storeItems) {
      await this.prisma.storeItem.create({ data: item });
    }
    return { message: "Mağaza başarıyla dolduruldu!" };
  }
}
