import { CharacterStat, TrackingEntry, Quest } from '@prisma/client';

export interface IQuestGenerator {
  generate(userStats: CharacterStat[], recentEntries: TrackingEntry[]): Partial<Quest>[];
}
