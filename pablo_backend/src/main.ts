import 'dotenv/config';
import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { ValidationPipe } from '@nestjs/common';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  
  // Mobil uygulamanın bağlanabilmesi için CORS aktif ediliyor
  app.enableCors(); 
  
  // DTO kurallarının (class-validator) otomatik çalışması için ValidationPipe eklendi
  app.useGlobalPipes(new ValidationPipe({
    whitelist: true, // DTO'da olmayan fazla verileri otomatik atar
  }));
  
  await app.listen(process.env.PORT ?? 3000);
}
bootstrap();
