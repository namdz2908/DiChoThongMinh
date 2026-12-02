import { Module } from '@nestjs/common';
import { DatabaseModule } from '../database/prisma.module';
import { AuthenticatedUserGuard } from '../common/auth/authenticated-user';
import { GroupDomainService } from '../common/domain/group-domain.service';
import { ShoppingController } from './shopping.controller';
import { ShoppingService } from './shopping.service';

@Module({
  imports: [DatabaseModule],
  controllers: [ShoppingController],
  providers: [ShoppingService, GroupDomainService, AuthenticatedUserGuard],
  exports: [ShoppingService],
})
export class ShoppingModule {}
