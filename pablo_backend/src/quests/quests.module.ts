import { Module } from '@nestjs/common';
import { QuestsController } from './quests.controller';
import { QuestsService } from './quests.service';
import { PrismaModule } from '../prisma/prisma.module';
import { DailyQuestGenerator } from './generators/daily-quest.generator';
import { RecoveryQuestGenerator } from './generators/recovery-quest.generator';
import { WeeklyQuestGenerator } from './generators/weekly-quest.generator';
import { MonthlyQuestGenerator } from './generators/monthly-quest.generator';

@Module({
  imports: [PrismaModule],
  controllers: [QuestsController],
  providers: [
    QuestsService, 
    DailyQuestGenerator, 
    RecoveryQuestGenerator,
    WeeklyQuestGenerator,
    MonthlyQuestGenerator
  ],
  exports: [QuestsService]
})
export class QuestsModule {}
