import { Module } from '@nestjs/common';
import { TrackingService } from './tracking.service';
import { TrackingController } from './tracking.controller';
import { QuestsModule } from '../quests/quests.module';
import { AchievementsService } from './achievements.service';

@Module({
  imports: [QuestsModule],
  providers: [TrackingService, AchievementsService],
  controllers: [TrackingController]
})
export class TrackingModule {}
