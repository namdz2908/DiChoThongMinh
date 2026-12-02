import { UnauthorizedException } from '@nestjs/common';
import { AuthenticatedUserGuard } from './authenticated-user';

describe('AuthenticatedUserGuard', () => {
  it('rejects requests when the authentication layer did not provide an identity', () => {
    const context = { switchToHttp: () => ({ getRequest: () => ({}) }) };
    expect(() =>
      new AuthenticatedUserGuard().canActivate(context as never),
    ).toThrow(UnauthorizedException);
  });
});
