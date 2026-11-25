import { Controller, Get, Post, Param, UseGuards, Request, Query } from '@nestjs/common';
import { QuestsService } from './quests.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard)
@Controller('quests')
export class QuestsController {
  constructor(private readonly questsService: QuestsService) {}

  @Get('my-quests')
  async getMyQuests(@Request() req: any, @Query('date') date?: string) {
    return this.questsService.getMyQuests(req.user.sub, date);
  }

  @Post('user-quest/:id/complete')
  async completeQuest(@Request() req: any, @Param('id') userQuestId: string, @Query('date') date?: string) {
    return this.questsService.completeQuest(req.user.sub, userQuestId, date);
  }
}
