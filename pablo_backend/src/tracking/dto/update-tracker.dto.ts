import { IsBoolean, IsNumber, IsOptional, ValidateIf } from 'class-validator';

export class UpdateTrackerDto {
  @ValidateIf((_, value) => value !== undefined)
  @IsBoolean()
  isEnabled?: boolean;

  // null: otomatik hedefe dön
  @IsOptional()
  @IsNumber({ allowNaN: false, allowInfinity: false })
  dailyGoal?: number | null;
}
