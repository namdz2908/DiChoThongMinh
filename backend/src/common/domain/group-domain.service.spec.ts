import {
  ConflictException,
  ForbiddenException,
  NotFoundException,
} from '@nestjs/common';
import { GroupDomainService } from './group-domain.service';

jest.mock('../../database/prisma.service', () => ({ PrismaService: class {} }));

describe('GroupDomainService', () => {
  it('derives the only group from the verified user identity', async () => {
    const prisma = {
      groupMember: {
        findMany: jest.fn().mockResolvedValue([{ groupId: 'group-a' }]),
      },
    };
    const service = new GroupDomainService(prisma as never);
    await expect(service.contextForUser('user-a')).resolves.toEqual({
      userId: 'user-a',
      groupId: 'group-a',
    });
  });

  it('rejects ambiguous multiple group memberships', async () => {
    const prisma = {
      groupMember: {
        findMany: jest
          .fn()
          .mockResolvedValue([{ groupId: 'group-a' }, { groupId: 'group-b' }]),
      },
    };
    const service = new GroupDomainService(prisma as never);
    await expect(service.contextForUser('user-a')).rejects.toBeInstanceOf(
      ConflictException,
    );
  });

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
