import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import type { Request } from 'express';

export interface AuthenticatedUser {
  id: string;
}

export interface AuthenticatedRequest extends Request {
  user: AuthenticatedUser;
}

/**
 * Integration seam for Nam's JWT strategy. A successful strategy must attach
 * a verified user with an id to request.user. Client supplied ids are ignored.
 */
@Injectable()
export class AuthenticatedUserGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    const request = context
      .switchToHttp()
      .getRequest<Partial<AuthenticatedRequest>>();
    if (
      !request.user ||
      typeof request.user.id !== 'string' ||
      !request.user.id
    ) {
      throw new UnauthorizedException('Authenticated user is required');
    }
    return true;
  }
}
