import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { ValidationPipe } from '@nestjs/common/pipes/validation.pipe';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  app.setGlobalPrefix('it4788');
  app.useGlobalPipes(new ValidationPipe()); // Kích hoạt ValidationPipe toàn cục để tự động validate các DTO
  await app.listen(process.env.PORT ?? 3000);
}
bootstrap();
