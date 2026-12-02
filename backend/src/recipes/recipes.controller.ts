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
import {
  CreateRecipeDto,
  RecipeQueryDto,
  UpdateRecipeDto,
} from './dto/recipe.dto';
import { RecipesService } from './recipes.service';

@Controller('groups/:groupId/recipes')
@UseGuards(AuthenticatedUserGuard)
export class RecipesController {
  constructor(private readonly recipes: RecipesService) {}

  private context(req: AuthenticatedRequest, groupId: string) {
    return { userId: req.user.id, groupId };
  }

  @Post()
  create(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Body() dto: CreateRecipeDto,
  ) {
    return this.recipes.create(this.context(req, groupId), dto);
  }

  @Get()
  findAll(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Query() query: RecipeQueryDto,
  ) {
    return this.recipes.findAll(this.context(req, groupId), query);
  }

  @Get(':id')
  findOne(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
  ) {
    return this.recipes.findOne(this.context(req, groupId), id);
  }

  @Patch(':id')
  update(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
    @Body() dto: UpdateRecipeDto,
  ) {
    return this.recipes.update(this.context(req, groupId), id, dto);
  }

  @Delete(':id')
  remove(
    @Req() req: AuthenticatedRequest,
    @Param('groupId') groupId: string,
    @Param('id') id: string,
  ) {
    return this.recipes.remove(this.context(req, groupId), id);
  }
}
