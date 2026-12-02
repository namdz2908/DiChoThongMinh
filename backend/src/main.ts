import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module';
import { ValidationPipe } from '@nestjs/common/pipes/validation.pipe';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);
  app.setGlobalPrefix('it4788');
  app.useGlobalPipes(
    new ValidationPipe({
      transform: true,
      whitelist: true, // Loại bỏ các thuộc tính không có trong DTO
      forbidNonWhitelisted: true, // Ném lỗi nếu có thuộc tính không có trong DTO
    }),
  ); // Kích hoạt ValidationPipe toàn cục để tự động validate các DTO
  await app.listen(process.env.PORT ?? 3000);
}
void bootstrap();
