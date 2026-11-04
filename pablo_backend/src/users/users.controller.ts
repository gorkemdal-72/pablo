import { Controller, Put, Body, UseGuards, Request } from '@nestjs/common';
import { UsersService } from './users.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard)
@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  @Put('profile')
  async updateProfile(@Request() req: any, @Body() body: { username?: string, email?: string, isPrivate?: boolean }) {
    return this.usersService.updateUser(req.user.sub, body);
  }
}
