import { IsIn } from 'class-validator';
import { DIFFICULTIES } from '../difficulty';

export class SetDifficultyDto {
  @IsIn([...DIFFICULTIES], { message: 'Zorluk EASY, NORMAL veya HARD olmalı.' })
  difficulty: string;
}
