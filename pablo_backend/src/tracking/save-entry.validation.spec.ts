import { BadRequestException } from '@nestjs/common';
import { TrackingService } from './tracking.service';
import { levelForXp } from './xp';

describe('TrackingService.saveEntry doğrulama', () => {
  const prisma = {
    trackingEntry: { findUnique: jest.fn().mockResolvedValue(null), upsert: jest.fn().mockResolvedValue({}) },
    user: { update: jest.fn().mockResolvedValue({ totalXp: 100, level: 1 }) },
  };
  const quests = { evaluateActiveQuests: jest.fn() };
  const service = new TrackingService(prisma as any, quests as any, {} as any);

  const today = () => {
    const d = new Date();
    return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  };

  afterEach(() => { delete process.env.NODE_ENV; });

  it('üst sınırı aşan değeri reddeder', async () => {
    await expect(service.saveEntry('u', { type: 'steps', value: 999999, date: today(), source: 'sensor' }))
      .rejects.toThrow(BadRequestException);
  });

  it('production: elle girilen adımı reddeder', async () => {
    process.env.NODE_ENV = 'production';
    await expect(service.saveEntry('u', { type: 'steps', value: 5000, date: today(), source: 'manual' }))
      .rejects.toThrow('sensöründen');
  });

  it('production: elle girilen egzersizi reddeder, suyu kabul eder', async () => {
    process.env.NODE_ENV = 'production';
    await expect(service.saveEntry('u', { type: 'exercise', value: 30, date: today(), source: 'manual' }))
      .rejects.toThrow('sensöründen');
    await expect(service.saveEntry('u', { type: 'water', value: 3, date: today(), source: 'manual' }))
      .resolves.toBeDefined();
  });

  it('production: eski tarihi reddeder', async () => {
    process.env.NODE_ENV = 'production';
    await expect(service.saveEntry('u', { type: 'sleep', value: 7, date: '2020-01-01', source: 'manual' }))
      .rejects.toThrow('bugün ve dün');
  });

  it('production: bugünkü sensör adımını kabul eder', async () => {
    process.env.NODE_ENV = 'production';
    await expect(service.saveEntry('u', { type: 'steps', value: 5000, date: today(), source: 'sensor' }))
      .resolves.toBeDefined();
    expect(prisma.trackingEntry.upsert).toHaveBeenCalled();
  });

  it('level XP ile uyumlu', () => {
    expect(levelForXp(0)).toBe(1);
    expect(levelForXp(4999)).toBe(1);
    expect(levelForXp(5000)).toBe(2);
    expect(levelForXp(-10)).toBe(1);
  });
});
