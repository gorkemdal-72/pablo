import { Module } from '@nestjs/common';
import { AuthService } from './auth.service';
import { AuthController } from './auth.controller';
import { UsersModule } from '../users/users.module';
import { JwtModule } from '@nestjs/jwt';

@Module({
  imports: [
    UsersModule,
    JwtModule.register({
      global: true,
      secret: process.env.JWT_SECRET || 'super-secret-key-for-pablo',
      signOptions: { expiresIn: '7d' }, // Token 7 gün geçerli olsun
    }),
  ],
  providers: [AuthService],
  controllers: [AuthController],
})
export class AuthModule {}
