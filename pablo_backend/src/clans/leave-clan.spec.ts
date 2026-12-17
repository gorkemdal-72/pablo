import { BadRequestException } from '@nestjs/common';
import { ClansService } from './clans.service';

describe('ClansService.leaveClan', () => {
  const setup = (member: any, oldest: any) => {
    const tx = {
      clanMember: {
        findUnique: jest.fn().mockResolvedValue(member),
        delete: jest.fn(),
        findFirst: jest.fn().mockResolvedValue(oldest),
        update: jest.fn(),
      },
      clan: { delete: jest.fn() },
    };
    const prisma = { $transaction: (cb: any) => cb(tx) };
    return { tx, service: new ClansService(prisma as any) };
  };

  it('klanda olmayan kullanıcıyı reddeder', async () => {
    const { service } = setup(null, null);
    await expect(service.leaveClan('u')).rejects.toThrow(BadRequestException);
  });

  it('son üye çıkınca klanı siler', async () => {
    const { tx, service } = setup({ id: 'm', clanId: 'c', role: 'ADMIN' }, null);
    await service.leaveClan('u');
    expect(tx.clan.delete).toHaveBeenCalledWith({ where: { id: 'c' } });
  });

  it('kurucu çıkınca en eski üye kurucu olur', async () => {
    const { tx, service } = setup({ id: 'm', clanId: 'c', role: 'ADMIN' }, { id: 'old' });
    await service.leaveClan('u');
    expect(tx.clanMember.update).toHaveBeenCalledWith({ where: { id: 'old' }, data: { role: 'ADMIN' } });
    expect(tx.clan.delete).not.toHaveBeenCalled();
  });

  it('normal üye çıkınca rol değişmez', async () => {
    const { tx, service } = setup({ id: 'm', clanId: 'c', role: 'MEMBER' }, { id: 'old' });
    await service.leaveClan('u');
    expect(tx.clanMember.update).not.toHaveBeenCalled();
  });
});
