import { Controller, Post, Get, Body, UseGuards, Request, Query, NotFoundException, Param } from '@nestjs/common';
import { TrackingService } from './tracking.service';
import { SaveEntryDto } from './dto/save-entry.dto';
import { StartFocusDto } from './dto/start-focus.dto';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard) // Bu endpointleri sadece giriş yapmış kullanıcılar (JWT Token) çağırabilir
@Controller('tracking')
export class TrackingController {
  constructor(private readonly trackingService: TrackingService) {}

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
  async simulateDay(@Request() req: any, @Body() body: { date?: string }) {
    // Tüm kullanıcıların statlarını yeniden hesaplar; production'da kimse çağıramamalı
    if (process.env.NODE_ENV === 'production') throw new NotFoundException();
    await this.trackingService.calculateDailyCharacterLevels(body.date);
    
    // Test amaçlı: QuestsService'in "bugün görev ürettik mi" ve "görevlerin süresi doldu mu" 
    // kontrollerini aşmak için tüm mevcut görevlerin assignedAt ve endDate tarihlerini 1 gün eskiye çekiyoruz.
    const prisma = (this.trackingService as any).prisma;
    if (prisma) {
      const quests = await prisma.userQuest.findMany({ where: { userId: req.user.sub } });
      for (const q of quests) {
        const newAssigned = new Date(q.assignedAt);
        newAssigned.setDate(newAssigned.getDate() - 1);
        
        let newEnd = null;
        if (q.endDate) {
          newEnd = new Date(q.endDate);
          newEnd.setDate(newEnd.getDate() - 1);
        }

          await prisma.userQuest.update({
            where: { id: q.id },
            data: { 
              assignedAt: newAssigned,
              ...(newEnd ? { endDate: newEnd } : {})
            }
          });
        }
        
        // Simüle edilen gün için taze görevleri yeni tarihe göre üret!
        if (body.date) {
          const virtualDate = new Date(body.date);
          await this.trackingService['questsService'].generateQuestsForUser(req.user.sub, virtualDate);
        }
      }

    return { success: true, message: 'Gün atlatıldı ve statüler hesaplandı.' };
  }

  @Get('entries/today')
  async getTodayEntries(@Request() req: any, @Query('date') date?: string) {
    return this.trackingService.getTodayEntries(req.user.sub, date);
  }
}
