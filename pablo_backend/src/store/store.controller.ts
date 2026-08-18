import { Controller, Get, Post, Param, UseGuards, Request } from '@nestjs/common';
import { StoreService } from './store.service';
import { AuthGuard } from '../auth/auth.guard';

@UseGuards(AuthGuard)
@Controller('store')
export class StoreController {
  constructor(private readonly storeService: StoreService) {}

  @Get('items')
  async getStoreItems() {
    return this.storeService.getStoreItems();
  }

  @Get('inventory')
  async getInventory(@Request() req: any) {
    return this.storeService.getInventory(req.user.sub);
  }

  @Post('buy/:id')
  async buyItem(@Request() req: any, @Param('id') itemId: string) {
    return this.storeService.buyItem(req.user.sub, itemId);
  }

  @Post('equip/:id')
  async equipItem(@Request() req: any, @Param('id') itemId: string) {
    return this.storeService.equipItem(req.user.sub, itemId);
  }
}
