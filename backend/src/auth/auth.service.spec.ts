jest.mock('@nestjs/jwt', () => ({
  JwtService: class JwtService {},
}));
jest.mock('../database/prisma.service', () => ({
  PrismaService: class PrismaService {},
}));
jest.mock('../mail/mail.service', () => ({
  MailService: class MailService {},
}));

import { Test, TestingModule } from '@nestjs/testing';
import { AuthService } from './auth.service';
import { PrismaService } from '../database/prisma.service';
import { MailService } from '../mail/mail.service';
import { JwtService } from '@nestjs/jwt';
import { ForbiddenException, UnauthorizedException } from '@nestjs/common';
import { hashPasswordHelper } from '../common/utils/hashPassword';

describe('AuthService', () => {
  let service: AuthService;
  let prisma: {
    user: {
      findFirst: jest.Mock;
    };
  };
  let jwtService: {
    signAsync: jest.Mock;
  };

  beforeEach(async () => {
    prisma = {
      user: {
        findFirst: jest.fn(),
      },
    };
    jwtService = {
      signAsync: jest.fn().mockResolvedValue('signed-access-token'),
    };

    const module: TestingModule = await Test.createTestingModule({
      providers: [
        AuthService,
        { provide: PrismaService, useValue: prisma },
        { provide: MailService, useValue: {} },
        { provide: JwtService, useValue: jwtService },
      ],
    }).compile();

    service = module.get<AuthService>(AuthService);
  });

  it('should be defined', () => {
    expect(service).toBeDefined();
  });

  it('authenticates a verified active user and returns a signed access token', async () => {
    const passwordHash = await hashPasswordHelper('correct-password');
    prisma.user.findFirst.mockResolvedValue({
      id: 'user-id',
      email: 'person@example.com',
      fullName: 'Test User',
      passwordHash,
      emailVerifiedAt: new Date(),
      isActive: true,
    });

    await expect(
      service.login({
        email: ' Person@Example.com ',
        password: 'correct-password',
      }),
    ).resolves.toEqual({
      accessToken: 'signed-access-token',
      tokenType: 'Bearer',
      user: {
        id: 'user-id',
        email: 'person@example.com',
        fullName: 'Test User',
      },
    });
    expect(jwtService.signAsync).toHaveBeenCalledWith({
      sub: 'user-id',
      email: 'person@example.com',
    });
  });

  it('rejects invalid credentials without distinguishing an unknown email', async () => {
    prisma.user.findFirst.mockResolvedValue(null);

    await expect(
      service.login({ email: 'missing@example.com', password: 'wrong-password' }),
    ).rejects.toBeInstanceOf(UnauthorizedException);
    expect(jwtService.signAsync).not.toHaveBeenCalled();
  });

  it('rejects a wrong password', async () => {
    const passwordHash = await hashPasswordHelper('correct-password');
    prisma.user.findFirst.mockResolvedValue({
      id: 'user-id',
      email: 'person@example.com',
      fullName: 'Test User',
      passwordHash,
      emailVerifiedAt: new Date(),
      isActive: true,
    });

    await expect(
      service.login({ email: 'person@example.com', password: 'wrong-password' }),
    ).rejects.toBeInstanceOf(UnauthorizedException);
    expect(jwtService.signAsync).not.toHaveBeenCalled();
  });

  it('rejects an unverified account', async () => {
    const passwordHash = await hashPasswordHelper('correct-password');
    prisma.user.findFirst.mockResolvedValue({
      id: 'user-id',
      email: 'person@example.com',
      fullName: 'Test User',
      passwordHash,
      emailVerifiedAt: null,
      isActive: false,
    });

    await expect(
      service.login({ email: 'person@example.com', password: 'correct-password' }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(jwtService.signAsync).not.toHaveBeenCalled();
  });

  it('rejects an inactive account', async () => {
    const passwordHash = await hashPasswordHelper('correct-password');
    prisma.user.findFirst.mockResolvedValue({
      id: 'user-id',
      email: 'person@example.com',
      fullName: 'Test User',
      passwordHash,
      emailVerifiedAt: new Date(),
      isActive: false,
    });

    await expect(
      service.login({ email: 'person@example.com', password: 'correct-password' }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(jwtService.signAsync).not.toHaveBeenCalled();
  });
});
