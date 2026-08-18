import { BadRequestException, Injectable, UnauthorizedException } from '@nestjs/common';
import { UsersService } from '../users/users.service';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';
import { RegisterDto } from './dto/register.dto';
import { LoginDto } from './dto/login.dto';

@Injectable()
export class AuthService {
  constructor(
    private usersService: UsersService,
    private jwtService: JwtService,
  ) {}

  async register(dto: RegisterDto) {
    // E-posta ve kullanıcı adı kontrolü
    const existingUser = await this.usersService.findByEmail(dto.email);
    if (existingUser) {
      throw new BadRequestException('Bu e-posta adresi zaten kullanılıyor.');
    }

    const existingUsername = await this.usersService.findByUsername(dto.username);
    if (existingUsername) {
      throw new BadRequestException('Bu kullanıcı adı zaten kullanılıyor.');
    }

    // Şifreyi bcrypt ile hash'leme
    const hashedPassword = await bcrypt.hash(dto.password, 10);
    
    // Veritabanına kaydetme
    const user = await this.usersService.createUser({
      email: dto.email,
      username: dto.username,
      passwordHash: hashedPassword,
    });

    // Kayıt başarılıysa direkt login yapıp token dönelim
    return this.generateToken(user.id, user.email, user.username);
  }

  async login(dto: LoginDto) {
    const user = await this.usersService.findByEmail(dto.email);
    if (!user) {
      throw new UnauthorizedException('E-posta veya şifre hatalı.');
    }

    // Şifre kıyaslaması (düz metin vs hash)
    const isPasswordValid = await bcrypt.compare(dto.password, user.passwordHash);
    if (!isPasswordValid) {
      throw new UnauthorizedException('E-posta veya şifre hatalı.');
    }

    return this.generateToken(user.id, user.email, user.username);
  }

  // Ortak JWT üretim fonksiyonu
  private generateToken(userId: string, email: string, username: string) {
    const payload = { sub: userId, email, username };
    return {
      access_token: this.jwtService.sign(payload),
      user: {
        id: userId,
        email,
        username,
      }
    };
  }
}
