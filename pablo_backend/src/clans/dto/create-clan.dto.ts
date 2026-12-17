import { IsOptional, IsString, Matches, MaxLength } from 'class-validator';

export class CreateClanDto {
  // Başında/sonunda boşluk olmadan 3-30 karakter
  @Matches(/^\S.{1,28}\S$/, { message: 'Klan adı 3-30 karakter olmalı.' })
  name: string;

  @IsOptional()
  @IsString()
  @MaxLength(200, { message: 'Açıklama en fazla 200 karakter olabilir.' })
  description?: string;
}
