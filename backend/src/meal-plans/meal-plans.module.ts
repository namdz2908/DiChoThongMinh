import { Module } from '@nestjs/common';
import { AuthenticatedUserGuard } from '../common/auth/authenticated-user';
import { GroupDomainService } from '../common/domain/group-domain.service';
import { DatabaseModule } from '../database/prisma.module';
import { MealPlansController } from './meal-plans.controller';
import { MealPlansService } from './meal-plans.service';
import { ShoppingSuggestionsService } from './shopping-suggestions.service';

@Module({
  imports: [DatabaseModule],
  controllers: [MealPlansController],
  providers: [
    MealPlansService,
    ShoppingSuggestionsService,
    GroupDomainService,
    AuthenticatedUserGuard,
  ],
  exports: [MealPlansService, ShoppingSuggestionsService],
})
export class MealPlansModule {}
