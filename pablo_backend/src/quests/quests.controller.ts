import { Controller, Get, Post, Param, UseGuards, Request, BadRequestException } from '@nestjs/common';
import { QuestsService } from './quests.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard)
@Controller('quests')
export class QuestsController {
  constructor(private readonly questsService: QuestsService) {}

  @Post('generate')
  async generateQuests(@Request() req: any) {
    return this.questsService.generateQuestsForUser(req.user.sub);
  }

  @Get('available')
  async getAvailableQuests(@Request() req: any) {
    return this.questsService.getAvailableQuests(req.user.sub);
  }

  @Get('my-quests')
  async getMyQuests(@Request() req: any) {
    return this.questsService.getMyQuests(req.user.sub);
  }

  @Post(':id/assign')
  async assignQuest(@Request() req: any, @Param('id') questId: string) {
    return this.questsService.assignQuest(req.user.sub, questId);
  }

  @Post('user-quest/:id/complete')
  async completeQuest(@Request() req: any, @Param('id') userQuestId: string) {
    return this.questsService.completeQuest(req.user.sub, userQuestId);
  }
}
