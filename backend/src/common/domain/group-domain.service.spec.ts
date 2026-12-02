import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { GroupDomainService } from './group-domain.service';

jest.mock('../../database/prisma.service', () => ({ PrismaService: class {} }));

describe('GroupDomainService', () => {
  it('rejects a user who belongs to a different group', async () => {
    const prisma = {
      groupMember: { findUnique: jest.fn().mockResolvedValue(null) },
    };
    const service = new GroupDomainService(prisma as never);
    await expect(
      service.assertMember({ userId: 'user-a', groupId: 'group-b' }),
    ).rejects.toBeInstanceOf(ForbiddenException);
  });

  it('does not expose a food owned by another group', async () => {
    const prisma = { food: { findFirst: jest.fn().mockResolvedValue(null) } };
    const service = new GroupDomainService(prisma as never);
    await expect(
      service.assertFood('group-a', 'private-food-b'),
    ).rejects.toBeInstanceOf(NotFoundException);
  });
});
