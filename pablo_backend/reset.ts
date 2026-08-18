import { PrismaClient } from '@prisma/client';
import { PrismaPg } from '@prisma/adapter-pg';
import { Pool } from 'pg';
import * as dotenv from 'dotenv';
dotenv.config();

const pool = new Pool({ connectionString: process.env.DATABASE_URL });
const adapter = new PrismaPg(pool);
const prisma = new PrismaClient({ adapter });

async function main() {
  await prisma.trackingEntry.deleteMany({});
  await prisma.characterStat.deleteMany({});
  await prisma.userInventory.deleteMany({});
  await prisma.user.updateMany({ data: { totalXp: 0, level: 1, coinBalance: 0 } });
  console.log('All progress reset.');
}
main().finally(() => prisma.$disconnect());
