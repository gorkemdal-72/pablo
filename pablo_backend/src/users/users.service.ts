import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { Prisma, User } from '@prisma/client';

@Injectable()
export class UsersService {
  constructor(private prisma: PrismaService) {}

  async findByEmail(email: string): Promise<User | null> {
    return this.prisma.user.findUnique({ where: { email } });
  }

  async findByUsername(username: string): Promise<User | null> {
    return this.prisma.user.findUnique({ where: { username } });
  }

  async createUser(data: Prisma.UserCreateInput): Promise<User> {
    return this.prisma.user.create({ data });
  }

  async updateUser(userId: string, data: { username?: string, email?: string, isPrivate?: boolean }) {
    return this.prisma.user.update({
      where: { id: userId },
      data,
      select: {
        id: true,
        email: true,
        username: true,
        isPrivate: true,
        coinBalance: true,
        totalXp: true,
        level: true,
        createdAt: true,
        updatedAt: true,
      },
    }).catch((e) => {
      if (e.code === 'P2002') throw new BadRequestException('Bu kullanıcı adı veya e-posta zaten kullanılıyor.');
      throw e;
    });
  }
}
