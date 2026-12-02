import { ConflictException } from '@nestjs/common';
import {
  ShoppingItemStatus,
  ShoppingListStatus,
} from '../../generated/prisma/enums';
import { ShoppingService } from './shopping.service';

jest.mock('../database/prisma.service', () => ({ PrismaService: class {} }));

describe('ShoppingService state transitions', () => {
  const context = { userId: 'user-a', groupId: 'group-a' };

  it('does not complete a list with pending items', async () => {
    const prisma = { shoppingList: { update: jest.fn() } };
    const domain = { assertMember: jest.fn() };
    const service = new ShoppingService(prisma as never, domain as never);
    jest.spyOn(service, 'findOne').mockResolvedValue({
      id: 'list-a',
      status: ShoppingListStatus.OPEN,
      items: [{ status: ShoppingItemStatus.PENDING }],
    } as never);

    await expect(
      service.transition(context, 'list-a', {
        status: ShoppingListStatus.COMPLETED,
      }),
    ).rejects.toBeInstanceOf(ConflictException);
    expect(prisma.shoppingList.update).not.toHaveBeenCalled();
  });

  it('allows completed lists to be archived', async () => {
    const updated = { id: 'list-a', status: ShoppingListStatus.ARCHIVED };
    const prisma = {
      shoppingList: { update: jest.fn().mockResolvedValue(updated) },
    };
    const service = new ShoppingService(prisma as never, {} as never);
    jest.spyOn(service, 'findOne').mockResolvedValue({
      id: 'list-a',
      status: ShoppingListStatus.COMPLETED,
      items: [],
    } as never);

    await expect(
      service.transition(context, 'list-a', {
        status: ShoppingListStatus.ARCHIVED,
      }),
    ).resolves.toEqual(updated);
  });

  it('rejects modifications to completed lists', async () => {
    const service = new ShoppingService({} as never, {} as never);
    jest
      .spyOn(service, 'findOne')
      .mockResolvedValue({ status: ShoppingListStatus.COMPLETED } as never);
    await expect(service.remove(context, 'list-a')).rejects.toBeInstanceOf(
      ConflictException,
    );
  });
});
