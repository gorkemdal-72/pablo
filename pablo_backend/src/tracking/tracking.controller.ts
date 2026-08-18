import { Controller, Post, Get, Body, UseGuards, Request, Query } from '@nestjs/common';
import { TrackingService } from './tracking.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard) // Bu endpointleri sadece giriş yapmış kullanıcılar (JWT Token) çağırabilir
@Controller('tracking')
export class TrackingController {
  constructor(private readonly trackingService: TrackingService) {}

  // Dinamik olarak her türlü takip verisini kaydeder
  @Post('entry')
  async saveEntry(@Request() req: any, @Body() body: { type: string; value: number; date: string }) {
    // Mobil taraftan gelen dinamik veri girişi (steps, sleep, screenTime, focus vs.)
    return this.trackingService.saveEntry(req.user.sub, body.type, body.value, body.date);
  }

  // Geriye dönük uyumluluk (Mobil uygulamadaki mevcut step kodu kırılmasın diye)
  @Post('steps')
  async saveSteps(@Request() req: any, @Body() body: { steps: number; date: string }) {
    return this.trackingService.saveEntry(req.user.sub, 'steps', body.steps, body.date);
  }

  @Get('stats')
  async getCharacterStats(@Request() req: any, @Query('userId') queryUserId?: string) {
    const userId = queryUserId || req.user.sub;
    return this.trackingService.getCharacterStats(userId);
  }

  @Get('profile')
  async getUserProfile(@Request() req: any, @Query('userId') queryUserId?: string) {
    const userId = queryUserId || req.user.sub;
    return this.trackingService.getUserProfile(userId);
  }

  // Geliştirme/Test amaçlı gün atlatma (Cron Job simülasyonu)
  @Post('simulate-day')
  async simulateDay(@Body() body: { date?: string }) {
    await this.trackingService.calculateDailyCharacterLevels(body.date);
    return { success: true, message: 'Gün atlatıldı ve statüler hesaplandı.' };
  }

  @Get('entries/today')
  async getTodayEntries(@Request() req: any, @Query('date') date?: string) {
    return this.trackingService.getTodayEntries(req.user.sub, date);
  }
}
