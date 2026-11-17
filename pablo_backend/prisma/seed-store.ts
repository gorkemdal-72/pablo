import { PrismaClient } from '@prisma/client';
import { PrismaPg } from '@prisma/adapter-pg';
import { Pool } from 'pg';
import * as dotenv from 'dotenv';

dotenv.config();
const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const adapter = new PrismaPg(pool);
const prisma = new PrismaClient({ adapter });

async function main() {
  // assetUrl: uygulamadaki piksel çizimin anahtarı (pixel:<ad>). Unvanların görseli yok.
  const storeItems = [
    { name: 'Çaylak Yürüyüşçü', description: 'İsminin altında havalı duracak bir unvan.', category: 'title', price: 50 },
    { name: 'Odaklanma Ustası', description: 'Saatlerce odaklananlara özel unvan.', category: 'title', price: 500 },
    { name: 'Disiplin Tanrısı', description: 'Sadece en iradelilerin takabileceği unvan.', category: 'title', price: 2000 },

    { name: 'Sporcu Bandanası', description: 'Enerjik görünmek için birebir.', category: 'hat', price: 100, assetUrl: 'pixel:bandana' },
    { name: 'Korsan Şapkası', description: 'Denizlerin hakimi ol.', category: 'hat', price: 300, assetUrl: 'pixel:pirate' },
    { name: 'Kral Tacı', description: 'Sen bir lidersin, bu taç senin.', category: 'hat', price: 1000, assetUrl: 'pixel:crown' },

    { name: 'İnek Gözlüğü', description: 'Çok çalışmaktan gözlerin bozulduysa...', category: 'glasses', price: 150, assetUrl: 'pixel:nerd' },
    { name: 'Matrix Gözlüğü', description: 'Sistemin dışına çık!', category: 'glasses', price: 400, assetUrl: 'pixel:matrix' },
  ];

  // Silip yeniden yaratmak kullanıcıların çantasını (cascade) siliyordu; isme göre güncelle veya ekle
  for (const item of storeItems) {
    const existing = await prisma.storeItem.findFirst({ where: { name: item.name } });
    if (existing) {
      await prisma.storeItem.update({ where: { id: existing.id }, data: item });
    } else {
      await prisma.storeItem.create({ data: item });
    }
  }

  console.log('Mağaza güncellendi! Toplam:', storeItems.length, 'ürün.');
}

main().catch(console.error).finally(() => prisma.$disconnect());
