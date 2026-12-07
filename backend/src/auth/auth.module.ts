import { Module } from '@nestjs/common';
import { AuthService } from './auth.service';
import { AuthController } from './auth.controller';
import { JwtModule } from '@nestjs/jwt';
import { ConfigModule, ConfigService } from '@nestjs/config';
// import { UsersModule } from '@/modules/users/users.module';
import { PassportModule } from '@nestjs/passport';
import { MailModule } from '../mail/mail.module';
import { DatabaseModule } from '../database/prisma.module';
// import { LocalStrategy } from './passport/local.strategy';
// import { JwtStrategy } from './passport/jwt.strategy';

@Module({
  imports: [
    DatabaseModule,
    JwtModule.registerAsync({
      imports: [ConfigModule],
      useFactory: async (configService: ConfigService) => {
        const expiresIn = Number(
          configService.getOrThrow<string>('JWT_ACCESS_TOKEN_EXPIRATION'),
        );

        if (!Number.isInteger(expiresIn) || expiresIn <= 0) {
          throw new Error(
            'JWT_ACCESS_TOKEN_EXPIRATION must be a positive number of seconds',
          );
        }
        return {
          secret: configService.getOrThrow<string>('JWT_ACCESS_TOKEN_SECRET'),
          signOptions: { expiresIn },
        };
      },
      inject: [ConfigService],
    }),
    MailModule,
  ],
  controllers: [AuthController],
  providers: [AuthService],
  exports: [JwtModule],
})
export class AuthModule {}
