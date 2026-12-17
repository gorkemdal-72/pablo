import 'dotenv/config';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { ValidationPipe } from '@nestjs/common';

async function bootstrap() {
  // Kritik environment variable kontrolü
  if (!process.env.JWT_SECRET) {
    throw new Error('JWT_SECRET environment variable tanımlı değil! .env dosyasını kontrol edin.');
  }

  const app = await NestFactory.create(AppModule);
  
  // Mobil uygulamanın bağlanabilmesi için CORS aktif ediliyor (sadece izin verilen origin'ler)
  app.enableCors({
    origin: [
      'http://localhost:3000',       // Web geliştirme
      'http://localhost:8080',       // Flutter web
      'http://10.0.2.2:3000',       // Android emülatör
      // 'https://pabloapp.com',    // Production domain'i buraya eklenecek
    ],
    methods: ['GET', 'POST', 'PUT', 'DELETE'],
    credentials: true,
  });
  
  // DTO kurallarının (class-validator) otomatik çalışması için ValidationPipe eklendi
  app.useGlobalPipes(new ValidationPipe({
    whitelist: true, // DTO'da olmayan fazla verileri otomatik atar
  }));
  
  await app.listen(process.env.PORT ?? 3000);
}
bootstrap();
