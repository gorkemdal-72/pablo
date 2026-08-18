import { Module } from '@nestjs/common';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { PrismaModule } from './prisma/prisma.module';
import { UsersModule } from './users/users.module';
import { AuthModule } from './auth/auth.module';
import { TrackingModule } from './tracking/tracking.module';
import { ScheduleModule } from '@nestjs/schedule';
import { ClansModule } from './clans/clans.module';
import { FriendsModule } from './friends/friends.module';
import { LeaderboardModule } from './leaderboard/leaderboard.module';
import { QuestsModule } from './quests/quests.module';
import { StoreModule } from './store/store.module';
import { DebugController } from './debug.controller';

@Module({
  imports: [
    PrismaModule, 
    UsersModule, 
    AuthModule, 
    TrackingModule,
    ScheduleModule.forRoot(),
    ClansModule,
    FriendsModule,
    LeaderboardModule,
    QuestsModule,
    StoreModule,
  ],
  controllers: [AppController, DebugController],
  providers: [AppService],
})
export class AppModule {}
