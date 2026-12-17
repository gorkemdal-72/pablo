import { BadRequestException } from '@nestjs/common';
import { TrackingService } from './tracking.service';

describe('TrackingService.finishFocus', () => {
  const minutesAgo = (m: number) => new Date(Date.now() - m * 60000);

  const setup = (session: any, existingEntry: any = null, closed = 1) => {
    const prisma = {
      focusSession: {
        findFirst: jest.fn().mockResolvedValue(session),
        updateMany: jest.fn().mockResolvedValue({ count: closed }),
      },
      trackingEntry: { findUnique: jest.fn().mockResolvedValue(existingEntry) },
    };
    const service = new TrackingService(prisma as any, {} as any, {} as any);
    const saveEntry = jest.spyOn(service, 'saveEntry').mockResolvedValue({} as any);
    return { service, saveEntry };
  };

  it('planlanandan uzun süreyi plana kırpar', async () => {
    const { service, saveEntry } = setup({ id: 's', plannedMinutes: 25, startedAt: minutesAgo(300) });
    expect(await service.finishFocus('u', 's')).toEqual({ minutes: 25 });
    expect(saveEntry).toHaveBeenCalledWith('u', expect.objectContaining({ type: 'focus', value: 25, source: 'timer' }));
  });

  it('erken bitirince geçen süreyi günün toplamına ekler', async () => {
    const { service, saveEntry } = setup(
      { id: 's', plannedMinutes: 50, startedAt: minutesAgo(20) },
      { value: 30, source: 'manual' },
    );
    expect(await service.finishFocus('u', 's')).toEqual({ minutes: 20 });
    expect(saveEntry).toHaveBeenCalledWith('u', expect.objectContaining({ value: 50, source: 'manual' }));
  });

  it('başkasının veya bitmiş seansı reddeder', async () => {
    const { service } = setup(null);
    await expect(service.finishFocus('u', 's')).rejects.toThrow(BadRequestException);
  });

  it('çift tıklamada süre iki kez eklenmez', async () => {
    const { service, saveEntry } = setup({ id: 's', plannedMinutes: 25, startedAt: minutesAgo(25) }, null, 0);
    await expect(service.finishFocus('u', 's')).rejects.toThrow(BadRequestException);
    expect(saveEntry).not.toHaveBeenCalled();
  });
});
