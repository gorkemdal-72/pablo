import { Module } from '@nestjs/common';
import { TrackingService } from './tracking.service';
import { TrackingController } from './tracking.controller';
import { QuestsModule } from '../quests/quests.module';
import { AchievementsService } from './achievements.service';
import { TrackerSettingsService } from './tracker-settings.service';

@Module({
  imports: [QuestsModule],
  providers: [TrackingService, AchievementsService, TrackerSettingsService],
  controllers: [TrackingController]
})
export class TrackingModule {}
