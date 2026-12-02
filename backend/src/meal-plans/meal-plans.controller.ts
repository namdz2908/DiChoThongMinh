import {
  Body,
  Controller,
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
import {
  CreateMealPlanDto,
  MealPlanQueryDto,
  MealPlanTransitionDto,
  ShoppingSuggestionDto,
  UpdateMealPlanDto,
} from './dto/meal-plan.dto';
import { MealPlansService } from './meal-plans.service';
import { ShoppingSuggestionsService } from './shopping-suggestions.service';

@Controller('groups/:groupId')
@UseGuards(AuthenticatedUserGuard)
export class MealPlansController {
  constructor(
    private readonly plans: MealPlansService,
    private readonly suggestions: ShoppingSuggestionsService,
  ) {}

  private context(req: AuthenticatedRequest, groupId: string) {
    return { userId: req.user.id, groupId };
  }

  @Post('meal-plans')
  create(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Body() dto: CreateMealPlanDto,
  ) {
    return this.plans.create(this.context(req, groupId), dto);
  }

  @Get('meal-plans')
  findAll(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Query() query: MealPlanQueryDto,
  ) {
    return this.plans.findAll(this.context(req, groupId), query);
  }

  @Get('meal-plans/:id')
  findOne(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
  ) {
    return this.plans.findOne(this.context(req, groupId), id);
  }

  @Patch('meal-plans/:id')
  update(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: UpdateMealPlanDto,
  ) {
    return this.plans.update(this.context(req, groupId), id, dto);
  }

  @Patch('meal-plans/:id/status')
  transition(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: MealPlanTransitionDto,
  ) {
    return this.plans.transition(this.context(req, groupId), id, dto);
  }

  @Post('shopping-suggestions/preview')
  preview(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Body() dto: ShoppingSuggestionDto,
  ) {
    return this.suggestions.preview(this.context(req, groupId), dto);
  }
}
