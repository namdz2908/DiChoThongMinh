import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import { AuthenticatedUserGuard } from '../common/auth/authenticated-user';
import type { AuthenticatedRequest } from '../common/auth/authenticated-user';
import { ShoppingService } from './shopping.service';
import {
  AssignShoppingListDto,
  CreateShoppingItemDto,
  CreateShoppingListDto,
  ShoppingListQueryDto,
  TransitionShoppingListDto,
  UpdateShoppingItemDto,
  UpdateShoppingListDto,
} from './dto/shopping.dto';

@Controller('groups/:groupId/shopping-lists')
@UseGuards(AuthenticatedUserGuard)
export class ShoppingController {
  constructor(private readonly shopping: ShoppingService) {}

  private context(request: AuthenticatedRequest, groupId: string) {
    return { userId: request.user.id, groupId };
  }

  @Post()
  create(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Body() dto: CreateShoppingListDto,
  ) {
    return this.shopping.create(this.context(req, groupId), dto);
  }

  @Get()
  findAll(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Query() query: ShoppingListQueryDto,
  ) {
    return this.shopping.findAll(this.context(req, groupId), query);
  }

  @Get(':id')
  findOne(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
  ) {
    return this.shopping.findOne(this.context(req, groupId), id);
  }

  @Patch(':id')
  update(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: UpdateShoppingListDto,
  ) {
    return this.shopping.update(this.context(req, groupId), id, dto);
  }

  @Delete(':id')
  remove(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
  ) {
    return this.shopping.remove(this.context(req, groupId), id);
  }

  @Patch(':id/assignee')
  assign(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: AssignShoppingListDto,
  ) {
    return this.shopping.assign(this.context(req, groupId), id, dto);
  }

  @Patch(':id/status')
  transition(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: TransitionShoppingListDto,
  ) {
    return this.shopping.transition(this.context(req, groupId), id, dto);
  }

  @Post(':id/items')
  addItem(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: CreateShoppingItemDto,
  ) {
    return this.shopping.addItem(this.context(req, groupId), id, dto);
  }

  @Patch(':id/items/:itemId')
  updateItem(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Param('itemId') itemId: string,
    @Body() dto: UpdateShoppingItemDto,
  ) {
    return this.shopping.updateItem(
      this.context(req, groupId),
      id,
      itemId,
      dto,
    );
  }

  @Delete(':id/items/:itemId')
  removeItem(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Param('itemId') itemId: string,
  ) {
    return this.shopping.removeItem(this.context(req, groupId), id, itemId);
  }
}
