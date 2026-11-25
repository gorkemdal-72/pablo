import { Injectable, OnModuleInit } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';
import { PrismaPg } from '@prisma/adapter-pg';
import { Pool } from 'pg';

@Injectable()
export class PrismaService extends PrismaClient implements OnModuleInit {
  constructor() {
    const connectionString = process.env.DATABASE_URL;
    // Yerel `prisma dev` veritabanı eşzamanlı bağlantılarda sorguları karıştırıyor (08P01/34000 hataları)
    const max = process.env.NODE_ENV === 'production' ? 10 : 1;
    const pool = new Pool({ connectionString, max });
    const adapter = new PrismaPg(pool);
    super({ adapter });
  }

  async onModuleInit() {
    await this.$connect();
  }
}
