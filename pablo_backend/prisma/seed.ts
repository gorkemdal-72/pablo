import { PrismaClient } from '@prisma/client';
const prisma = new PrismaClient();

async function main() {
  // Önce mevcut görevleri temizle (Eğer test sırasında birden fazla kez çalıştırılırsa diye)
  await prisma.quest.deleteMany();

  console.log('Dinamik görev sistemi devrede olduğu için eski statik görevler silindi.');

  // Mevcut mağaza ürünlerini temizle
  await prisma.storeItem.deleteMany();

  const storeItems = [
    { name: 'Çaylak Yürüyüşçü', description: 'İsminin altında havalı duracak bir unvan.', category: 'title', price: 50 },
    { name: 'Odaklanma Ustası', description: 'Saatlerce ders/iş çalışanlara özel unvan.', category: 'title', price: 500 },
    { name: 'Disiplin Tanrısı', description: 'Sadece en iradelilerin takabileceği unvan.', category: 'title', price: 2000 },
    
    { name: 'Sporcu Bandanası', description: 'Enerjik görünmek için birebir.', category: 'hat', price: 100 },
    { name: 'Korsan Şapkası', description: 'Aarrrgh! Denizlerin hakimi ol.', category: 'hat', price: 300 },
    { name: 'Kral Tacı', clanDescription: 'Sen bir lidersin, bu taç senin.', category: 'hat', price: 1000 },
    
    { name: 'İnek Gözlüğü', description: 'Çok çalışmaktan gözlerin bozulduysa...', category: 'glasses', price: 150 },
    { name: 'Matrix Gözlüğü', description: 'Sistemin dışına çık!', category: 'glasses', price: 400 },
  ];

  for (const item of storeItems) {
    await prisma.storeItem.create({
      data: {
        name: item.name,
        description: item.description || item.clanDescription || '',
        category: item.category,
        price: item.price,
      }
    });
  }
  console.log('Mağaza ürünleri başarıyla dolduruldu! Toplam:', storeItems.length, 'ürün eklendi.');
}

main()
  .catch((e) => {
    console.error(e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
