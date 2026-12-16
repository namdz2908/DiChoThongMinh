import { BadRequestException, Injectable } from '@nestjs/common';
import { Decimal } from '@prisma/client/runtime/client';
import { GroupDomainService } from '../common/domain/group-domain.service';
import type { RequestContext } from '../common/dto/pagination.dto';
import { PrismaService } from '../database/prisma.service';
import { MealSuggestionDto } from './dto/meal-plan.dto';

interface Stock {
  total: Decimal;
  expiringSoon: Decimal;
}

@Injectable()
export class MealSuggestionsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly domain: GroupDomainService,
  ) {}

  async preview(context: RequestContext, dto: MealSuggestionDto) {
    await this.domain.assertMember(context);
    const requestedServings = dto.servings
      ? new Decimal(dto.servings)
      : undefined;
    if (requestedServings?.lte(0)) {
      throw new BadRequestException('Servings must be positive');
    }

    const today = this.startOfUtcDay(new Date());
    const soon = new Date(today);
    soon.setUTCDate(soon.getUTCDate() + 3);
    const [recipes, fridge] = await Promise.all([
      this.prisma.recipe.findMany({
        where: {
          OR: [{ groupId: null }, { groupId: context.groupId }],
          ingredients: { some: {} },
        },
        include: {
          ingredients: {
            include: { food: true, unit: true },
            orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }],
          },
        },
      }),
      this.prisma.fridgeItem.findMany({
        where: {
          groupId: context.groupId,
          quantity: { gt: 0 },
          OR: [{ expiryDate: null }, { expiryDate: { gte: today } }],
        },
        select: {
          foodId: true,
          unitId: true,
          quantity: true,
          expiryDate: true,
        },
      }),
    ]);

    const stock = new Map<string, Stock>();
    for (const lot of fridge) {
      const key = this.key(lot.foodId, lot.unitId);
      const current = stock.get(key) ?? {
        total: new Decimal(0),
        expiringSoon: new Decimal(0),
      };
      current.total = current.total.add(lot.quantity);
      if (lot.expiryDate && lot.expiryDate <= soon) {
        current.expiringSoon = current.expiringSoon.add(lot.quantity);
      }
      stock.set(key, current);
    }

    const suggestions = recipes.map((recipe) => {
      let factor = new Decimal(1);
      const warnings: string[] = [];
      if (requestedServings != null) {
        if (recipe.servings == null || recipe.servings.lte(0)) {
          warnings.push('Recipe has no base servings; quantities are unscaled');
        } else {
          factor = requestedServings.div(recipe.servings);
        }
      }

      let coverageSum = new Decimal(0);
      let expiringPriority = new Decimal(0);
      const ingredients = recipe.ingredients.map((ingredient) => {
        const required = ingredient.quantity.mul(factor);
        const available = stock.get(
          this.key(ingredient.foodId, ingredient.unitId),
        ) ?? { total: new Decimal(0), expiringSoon: new Decimal(0) };
        const usable = Decimal.min(available.total, required);
        const missing = required.sub(usable);
        coverageSum = coverageSum.add(usable.div(required));
        expiringPriority = expiringPriority.add(
          Decimal.min(available.expiringSoon, required).div(required),
        );
        return {
          foodId: ingredient.foodId,
          foodName: ingredient.food.name,
          unitId: ingredient.unitId,
          unit: ingredient.unit.abbreviation,
          required: required.toFixed(3),
          available: available.total.toFixed(3),
          missing: missing.toFixed(3),
        };
      });
      const coverage = coverageSum.div(recipe.ingredients.length).mul(100);
      return {
        recipeId: recipe.id,
        recipeName: recipe.name,
        scope: recipe.groupId == null ? 'COMMON' : 'GROUP',
        requestedServings: requestedServings?.toFixed(2) ?? null,
        coveragePercent: coverage.toDecimalPlaces(1).toNumber(),
        canCookNow: ingredients.every((item) =>
          new Decimal(item.missing).eq(0),
        ),
        expiringSoonScore: expiringPriority.toDecimalPlaces(3).toNumber(),
        ingredients,
        warnings,
      };
    });

    suggestions.sort(
      (a, b) =>
        Number(b.canCookNow) - Number(a.canCookNow) ||
        b.coveragePercent - a.coveragePercent ||
        b.expiringSoonScore - a.expiringSoonScore ||
        a.recipeName.localeCompare(b.recipeName),
    );

    return {
      suggestions: suggestions.slice(0, dto.maxResults ?? 10),
      policy: {
        mutation: 'preview-only; inventory is not changed',
        units:
          'ingredients match inventory only when foodId and unitId are identical',
        expiry:
          'expired lots are ignored; lots expiring within three days are used as a ranking signal',
        dietaryPreferences:
          'not applied in this MVP; dietary and allergen filtering is a later integration',
      },
    };
  }

  private key(foodId: string, unitId: string) {
    return `${foodId}:${unitId}`;
  }

  private startOfUtcDay(value: Date): Date {
    return new Date(
      Date.UTC(value.getUTCFullYear(), value.getUTCMonth(), value.getUTCDate()),
    );
  }
}
