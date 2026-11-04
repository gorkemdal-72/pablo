import { IsIn, IsNumber, Matches, Min } from 'class-validator';

export const TRACKING_TYPES = ['steps', 'focus', 'sleep', 'screenTime'] as const;
export const ENTRY_SOURCES = ['sensor', 'manual'] as const;

export class SaveEntryDto {
  @IsIn([...TRACKING_TYPES], { message: 'Geçersiz takip türü.' })
  type: string;

  @IsNumber({ allowNaN: false, allowInfinity: false })
  @Min(0)
  value: number;

  // Kullanıcının kendi takvim günü (YYYY-MM-DD). Saat kısmı varsa yok sayılır.
  @Matches(/^\d{4}-\d{2}-\d{2}/, { message: 'Tarih YYYY-MM-DD formatında olmalı.' })
  date: string;

  @IsIn([...ENTRY_SOURCES], { message: 'Kaynak sensor veya manual olmalı.' })
  source: string;
}
