import { Controller, Post, Get, Body, Param, UseGuards, Request } from '@nestjs/common';
import { FriendsService } from './friends.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard)
@Controller('friends')
export class FriendsController {
  constructor(private readonly friendsService: FriendsService) {}

  @Post('request')
  async sendRequest(@Request() req: any, @Body() body: { username: string }) {
    return this.friendsService.sendRequest(req.user.sub, body.username);
  }

  @Post('accept/:id')
  async acceptRequest(@Request() req: any, @Param('id') friendshipId: string) {
    return this.friendsService.acceptRequest(req.user.sub, friendshipId);
  }

  @Get()
  async getFriends(@Request() req: any) {
    return this.friendsService.getFriends(req.user.sub);
  }

  @Get('pending')
  async getPendingRequests(@Request() req: any) {
    return this.friendsService.getPendingRequests(req.user.sub);
  }
}
