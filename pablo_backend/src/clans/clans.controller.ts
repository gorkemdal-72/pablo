import { Controller, Post, Get, Body, Param, UseGuards, Request } from '@nestjs/common';
import { ClansService } from './clans.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard)
@Controller('clans')
export class ClansController {
  constructor(private readonly clansService: ClansService) {}

  @Post('create')
  async createClan(@Request() req: any, @Body() body: { name: string; description: string }) {
    return this.clansService.createClan(req.user.sub, body.name, body.description);
  }

  @Post('join/:id')
  async joinClan(@Request() req: any, @Param('id') clanId: string) {
    return this.clansService.joinClan(req.user.sub, clanId);
  }

  @Get('my-clan')
  async getMyClan(@Request() req: any) {
    return this.clansService.getMyClan(req.user.sub);
  }

  @Get(':id')
  async getClan(@Param('id') clanId: string) {
    return this.clansService.getClan(clanId);
  }
}
