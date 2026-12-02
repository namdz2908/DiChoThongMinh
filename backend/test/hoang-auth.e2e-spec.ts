import {
  CanActivate,
  ExecutionContext,
  INestApplication,
  ValidationPipe,
} from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import { AuthenticatedUserGuard } from '../src/common/auth/authenticated-user';
import { ShoppingController } from '../src/shopping/shopping.controller';
import { ShoppingService } from '../src/shopping/shopping.service';

jest.mock('../src/database/prisma.service', () => ({
  PrismaService: class {},
}));

class FixtureAuthGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const request = context
      .switchToHttp()
      .getRequest<{ user?: { id: string } }>();
    request.user = { id: 'verified-user' };
    return true;
  }
}

describe('Hoang HTTP authentication seam (e2e)', () => {
  let app: INestApplication;
  const shopping = { findAll: jest.fn() };

  beforeAll(async () => {
    shopping.findAll.mockResolvedValue({
      data: [],
      meta: { page: 1, pageSize: 20, total: 0 },
    });
    const moduleRef = await Test.createTestingModule({
      controllers: [ShoppingController],
      providers: [
        AuthenticatedUserGuard,
        { provide: ShoppingService, useValue: shopping },
      ],
    })
      .overrideGuard(AuthenticatedUserGuard)
      .useClass(FixtureAuthGuard)
      .compile();
    app = moduleRef.createNestApplication();
    app.useGlobalPipes(
      new ValidationPipe({ transform: true, whitelist: true }),
    );
    await app.init();
  });

  afterAll(async () => app.close());

  it('uses only the identity supplied by the overridden authentication layer', async () => {
    const server = app.getHttpServer() as import('http').Server;
    await request(server)
      .get('/groups/group-a/shopping-lists?page=1&pageSize=20')
      .expect(200);

    expect(shopping.findAll).toHaveBeenCalledWith(
      { userId: 'verified-user', groupId: 'group-a' },
      expect.objectContaining({ page: 1, pageSize: 20 }),
    );
  });
});
