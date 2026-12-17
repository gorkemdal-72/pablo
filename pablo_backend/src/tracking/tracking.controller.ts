import { Controller, Post, Get, Put, Body, UseGuards, Request, Query, NotFoundException, Param } from '@nestjs/common';
import { TrackingService } from './tracking.service';
import { SaveEntryDto } from './dto/save-entry.dto';
import { StartFocusDto } from './dto/start-focus.dto';
import { UpdateTrackerDto } from './dto/update-tracker.dto';
import { SetDifficultyDto } from './dto/set-difficulty.dto';
import { TrackerSettingsService } from './tracker-settings.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard) // Bu endpointleri sadece giriş yapmış kullanıcılar (JWT Token) çağırabilir
@Controller('tracking')
export class TrackingController {
  constructor(
    private readonly trackingService: TrackingService,
    private readonly settingsService: TrackerSettingsService,
  ) {}

  // Dinamik olarak her türlü takip verisini kaydeder
  @Post('entry')
  async saveEntry(@Request() req: any, @Body() body: SaveEntryDto) {
    // Mobil taraftan gelen dinamik veri girişi (steps, sleep, screenTime, focus vs.)
    return this.trackingService.saveEntry(req.user.sub, body);
  }

  @Get('stats')
  async getCharacterStats(@Request() req: any, @Query('userId') queryUserId?: string) {
    const userId = queryUserId || req.user.sub;
    // Gizli profil kuralı burada da geçerli olsun
    const profile = await this.trackingService.getUserProfile(userId, userId === req.user.sub);
    return profile.stats;
  }

  @Get('profile')
  async getUserProfile(@Request() req: any, @Query('userId') queryUserId?: string, @Query('date') date?: string) {
    const userId = queryUserId || req.user.sub;
    const isOwnProfile = userId === req.user.sub;
    return this.trackingService.getUserProfile(userId, isOwnProfile, date);
  }

  @Get('settings')
  async getSettings(@Request() req: any, @Query('date') date?: string) {
    return this.settingsService.getSettings(req.user.sub, date);
  }

  @Put('settings/:type')
  async updateTracker(@Request() req: any, @Param('type') type: string, @Body() body: UpdateTrackerDto) {
    return this.settingsService.updateTracker(req.user.sub, type, body);
  }

  @Put('difficulty')
  async setDifficulty(@Request() req: any, @Body() body: SetDifficultyDto) {
    return this.settingsService.setDifficulty(req.user.sub, body.difficulty);
  }

  @Post('focus/start')
  async startFocus(@Request() req: any, @Body() body: StartFocusDto) {
    return this.trackingService.startFocus(req.user.sub, body.plannedMinutes);
  }

  @Get('focus/active')
  async getActiveFocus(@Request() req: any) {
    return this.trackingService.getActiveFocus(req.user.sub);
  }

  @Post('focus/:id/finish')
  async finishFocus(@Request() req: any, @Param('id') sessionId: string) {
    return this.trackingService.finishFocus(req.user.sub, sessionId);
  }

  // Geliştirme/Test amaçlı gün atlatma (Cron Job simülasyonu)
  @Post('simulate-day')
  async simulateDay(@Body() body: { date?: string }) {
    // Tüm kullanıcıların statlarını yeniden hesaplar; production'da kimse çağıramamalı
    if (process.env.NODE_ENV === 'production') throw new NotFoundException();
    await this.trackingService.calculateDailyCharacterLevels(body.date);
        return { success: true, message: 'Gün atlatıldı ve statüler hesaplandı.' };
  }

  @Get('entries/today')
  async getTodayEntries(@Request() req: any, @Query('date') date?: string) {
    return this.trackingService.getTodayEntries(req.user.sub, date);
  }
}
