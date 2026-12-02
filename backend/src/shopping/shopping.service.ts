import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import type { Prisma } from '../../generated/prisma/client';
import {
  ShoppingItemStatus,
  ShoppingListStatus,
} from '../../generated/prisma/enums';
import { Decimal } from '@prisma/client/runtime/client';
import { PrismaService } from '../database/prisma.service';
import { GroupDomainService } from '../common/domain/group-domain.service';
import type { RequestContext } from '../common/dto/pagination.dto';
import {
  AssignShoppingListDto,
  CreateShoppingItemDto,
  CreateShoppingListDto,
  ShoppingListQueryDto,
  TransitionShoppingListDto,
  UpdateShoppingItemDto,
  UpdateShoppingListDto,
} from './dto/shopping.dto';

const listInclude = {
  items: {
    include: { food: true, unit: true, product: true },
    orderBy: { createdAt: 'asc' as const },
  },
} satisfies Prisma.ShoppingListInclude;

@Injectable()
export class ShoppingService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly domain: GroupDomainService,
  ) {}

  async create(context: RequestContext, dto: CreateShoppingListDto) {
    await this.domain.assertMember(context);
    this.validateListAmounts(dto.budgetAmount);
    await this.domain.assertAssignee(context.groupId, dto.assignedToUserId);
    for (const item of dto.items ?? [])
      await this.validateItem(context.groupId, item);

    return this.prisma.shoppingList.create({
      data: {
        groupId: context.groupId,
        createdByUserId: context.userId,
        name: dto.name,
        note: dto.note,
        plannedDate: this.date(dto.plannedDate),
        budgetAmount: dto.budgetAmount,
        currency: dto.currency ?? 'VND',
        assignedToUserId: dto.assignedToUserId,
        items: dto.items?.length
          ? {
              create: dto.items.map((item) =>
                this.itemCreateData(context.groupId, item),
              ),
            }
          : undefined,
      },
      include: listInclude,
    });
  }

  async findAll(context: RequestContext, query: ShoppingListQueryDto) {
    await this.domain.assertMember(context);
    const where: Prisma.ShoppingListWhereInput = {
      groupId: context.groupId,
      status: query.status,
      plannedDate:
        query.from || query.to
          ? {
              gte: query.from ? this.date(query.from) : undefined,
              lte: query.to ? this.date(query.to) : undefined,
            }
          : undefined,
    };
    const skip = (query.page - 1) * query.pageSize;
    const [data, total] = await this.prisma.$transaction([
      this.prisma.shoppingList.findMany({
        where,
        include: listInclude,
        orderBy: [{ plannedDate: 'desc' }, { createdAt: 'desc' }],
        skip,
        take: query.pageSize,
      }),
      this.prisma.shoppingList.count({ where }),
    ]);
    return {
      data,
      meta: { page: query.page, pageSize: query.pageSize, total },
    };
  }

  async findOne(context: RequestContext, id: string) {
    await this.domain.assertMember(context);
    const list = await this.prisma.shoppingList.findFirst({
      where: { id, groupId: context.groupId },
      include: listInclude,
    });
    if (!list) throw new NotFoundException('Shopping list not found');
    return list;
  }

  async update(
    context: RequestContext,
    id: string,
    dto: UpdateShoppingListDto,
  ) {
    await this.requireOpen(context, id);
    this.validateListAmounts(dto.budgetAmount);
    await this.domain.assertAssignee(context.groupId, dto.assignedToUserId);
    if (dto.items) {
      for (const item of dto.items)
        await this.validateItem(context.groupId, item);
    }
    return this.prisma.$transaction(async (tx) => {
      if (dto.items) {
        await tx.shoppingListItem.deleteMany({
          where: { listId: id, groupId: context.groupId },
        });
      }
      return tx.shoppingList.update({
        where: {
          id,
          groupId: context.groupId,
          status: ShoppingListStatus.OPEN,
        },
        data: {
          name: dto.name,
          note: dto.note,
          plannedDate: dto.plannedDate ? this.date(dto.plannedDate) : undefined,
          budgetAmount: dto.budgetAmount,
          currency: dto.currency,
          assignedToUserId: dto.assignedToUserId,
          items: dto.items?.length
            ? {
                create: dto.items.map((item) =>
                  this.itemCreateData(context.groupId, item),
                ),
              }
            : undefined,
        },
        include: listInclude,
      });
    });
  }

  async remove(context: RequestContext, id: string) {
    await this.requireOpen(context, id);
    await this.prisma.shoppingList.delete({
      where: { id, groupId: context.groupId, status: ShoppingListStatus.OPEN },
    });
    return { deleted: true };
  }

  async assign(
    context: RequestContext,
    id: string,
    dto: AssignShoppingListDto,
  ) {
    await this.requireOpen(context, id);
    await this.domain.assertAssignee(context.groupId, dto.assignedToUserId);
    return this.prisma.shoppingList.update({
      where: { id, groupId: context.groupId, status: ShoppingListStatus.OPEN },
      data: {
        assignedToUserId: dto.assignedToUserId,
        items: {
          updateMany: {
            where: {},
            data: { assignedToUserId: dto.assignedToUserId },
          },
        },
      },
      include: listInclude,
    });
  }

  async transition(
    context: RequestContext,
    id: string,
    dto: TransitionShoppingListDto,
  ) {
    const list = await this.findOne(context, id);
    const next = dto.status as ShoppingListStatus;
    if (list.status === next) return list;
    const allowed: Record<ShoppingListStatus, ShoppingListStatus[]> = {
      OPEN: [ShoppingListStatus.COMPLETED, ShoppingListStatus.ARCHIVED],
      COMPLETED: [ShoppingListStatus.ARCHIVED],
      ARCHIVED: [],
    };
    if (!allowed[list.status].includes(next)) {
      throw new ConflictException(
        `Cannot transition shopping list from ${list.status} to ${next}`,
      );
    }
    if (
      next === ShoppingListStatus.COMPLETED &&
      list.items.some((item) => item.status === ShoppingItemStatus.PENDING)
    ) {
      throw new ConflictException(
        'Resolve all pending items before completing the list',
      );
    }
    try {
      return await this.prisma.shoppingList.update({
        where: { id, groupId: context.groupId, status: list.status },
        data: { status: next },
        include: listInclude,
      });
    } catch (error: unknown) {
      if (
        typeof error === 'object' &&
        error !== null &&
        'code' in error &&
        error.code === 'P2025'
      ) {
        throw new ConflictException(
          'Shopping list was changed by another request',
        );
      }
      throw error;
    }
  }

  async addItem(
    context: RequestContext,
    listId: string,
    dto: CreateShoppingItemDto,
  ) {
    await this.requireOpen(context, listId);
    await this.validateItem(context.groupId, dto);
    return this.prisma.shoppingListItem.create({
      data: { listId, ...this.itemCreateData(context.groupId, dto) },
      include: { food: true, unit: true, product: true },
    });
  }

  async updateItem(
    context: RequestContext,
    listId: string,
    itemId: string,
    dto: UpdateShoppingItemDto,
  ) {
    await this.requireOpen(context, listId);
    const current = await this.prisma.shoppingListItem.findFirst({
      where: { id: itemId, listId, groupId: context.groupId },
    });
    if (!current) throw new NotFoundException('Shopping item not found');
    const foodId = dto.foodId ?? current.foodId;
    await this.validateItem(context.groupId, {
      foodId,
      unitId: dto.unitId ?? current.unitId,
      productId:
        dto.productId === undefined ? current.productId : dto.productId,
      assignedToUserId: dto.assignedToUserId,
      quantityPlanned:
        dto.quantityPlanned ?? current.quantityPlanned.toString(),
    });
    const status = dto.status as ShoppingItemStatus | undefined;
    const purchasedQuantity =
      dto.quantityPurchased ?? current.quantityPurchased?.toString();
    if (
      dto.quantityPurchased != null &&
      new Decimal(dto.quantityPurchased).lt(0)
    ) {
      throw new BadRequestException('Purchased quantity cannot be negative');
    }
    if (dto.actualUnitPrice != null && new Decimal(dto.actualUnitPrice).lt(0)) {
      throw new BadRequestException('Actual price cannot be negative');
    }
    if (
      status === ShoppingItemStatus.PURCHASED &&
      (!purchasedQuantity || new Decimal(purchasedQuantity).lte(0))
    ) {
      throw new BadRequestException(
        'Purchased items require a positive purchased quantity',
      );
    }
    const clearsPurchase =
      status === ShoppingItemStatus.PENDING ||
      status === ShoppingItemStatus.CANCELLED;
    return this.prisma.shoppingListItem.update({
      where: { id: itemId },
      data: {
        foodId: dto.foodId,
        productId: dto.productId,
        unitId: dto.unitId,
        assignedToUserId: dto.assignedToUserId,
        quantityPlanned: dto.quantityPlanned,
        estimatedUnitPrice: dto.estimatedUnitPrice,
        quantityPurchased: clearsPurchase ? null : dto.quantityPurchased,
        actualUnitPrice: clearsPurchase ? null : dto.actualUnitPrice,
        status,
        note: dto.note,
      },
      include: { food: true, unit: true, product: true },
    });
  }

  async removeItem(context: RequestContext, listId: string, itemId: string) {
    await this.requireOpen(context, listId);
    const result = await this.prisma.shoppingListItem.deleteMany({
      where: { id: itemId, listId, groupId: context.groupId },
    });
    if (result.count !== 1)
      throw new NotFoundException('Shopping item not found');
    return { deleted: true };
  }

  private async requireOpen(context: RequestContext, id: string) {
    const list = await this.findOne(context, id);
    if (list.status !== ShoppingListStatus.OPEN) {
      throw new ConflictException('Only open shopping lists can be modified');
    }
    return list;
  }

  private async validateItem(groupId: string, dto: CreateShoppingItemDto) {
    if (new Decimal(dto.quantityPlanned).lte(0))
      throw new BadRequestException('Planned quantity must be positive');
    if (
      dto.estimatedUnitPrice != null &&
      new Decimal(dto.estimatedUnitPrice).lt(0)
    )
      throw new BadRequestException('Estimated price cannot be negative');
    await this.domain.assertFood(groupId, dto.foodId);
    await this.domain.assertUnit(dto.unitId);
    await this.domain.assertProduct(dto.foodId, dto.productId);
    await this.domain.assertAssignee(groupId, dto.assignedToUserId);
  }

  private itemCreateData(groupId: string, dto: CreateShoppingItemDto) {
    return {
      groupId,
      foodId: dto.foodId,
      productId: dto.productId,
      unitId: dto.unitId,
      assignedToUserId: dto.assignedToUserId,
      quantityPlanned: dto.quantityPlanned,
      estimatedUnitPrice: dto.estimatedUnitPrice,
      note: dto.note,
    };
  }

  private validateListAmounts(budget?: string | null) {
    if (budget != null && new Decimal(budget).lt(0)) {
      throw new BadRequestException('Budget cannot be negative');
    }
  }

  private date(value: string): Date {
    return new Date(`${value.slice(0, 10)}T00:00:00.000Z`);
  }
}
