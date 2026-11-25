import { IsBoolean, IsEmail, IsString, MinLength, ValidateIf } from 'class-validator';

const isSent = (_: unknown, value: unknown) => value !== undefined;

// Sadece bu alanlar değiştirilebilir. DTO'suz hâlinde istemci coinBalance, totalXp gibi alanları da yazabiliyordu.
export class UpdateProfileDto {
  @ValidateIf(isSent)
  @IsString()
  @MinLength(3, { message: 'Kullanıcı adı en az 3 karakter olmalıdır.' })
  username?: string;

  @ValidateIf(isSent)
  @IsEmail({}, { message: 'Geçerli bir e-posta adresi giriniz.' })
  email?: string;

  @ValidateIf(isSent)
  @IsBoolean()
  isPrivate?: boolean;
}
