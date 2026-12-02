import { Module } from '@nestjs/common';
import { AuthenticatedUserGuard } from '../common/auth/authenticated-user';
import { GroupDomainService } from '../common/domain/group-domain.service';
import { DatabaseModule } from '../database/prisma.module';
import { RecipesController } from './recipes.controller';
import { RecipesService } from './recipes.service';

@Module({
  imports: [DatabaseModule],
  controllers: [RecipesController],
  providers: [RecipesService, GroupDomainService, AuthenticatedUserGuard],
  exports: [RecipesService],
})
export class RecipesModule {}
