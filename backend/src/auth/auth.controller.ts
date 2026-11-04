import { Controller, Get, Post, Body, Patch, Param, Delete, UseGuards, Request } from '@nestjs/common';
import { AuthService } from './auth.service';
// import { LocalAuthGuard } from './passport/local-auth.guard';
// import { Public, ResponseMessage } from '@/decorators/customize';
import { RegisterDto, LoginDto, LogoutDTO } from './dto/auth.dto';
// import { MailerService } from '@nestjs-modules/mailer';


@Controller('user')
export class AuthController {
  constructor(private readonly authService: AuthService) { }

  @Post('login')
  handleLogin(@Body() loginDto: LoginDto) {

  }

  @Post('')
  handleRegister(@Body() registerDto: RegisterDto) {

  }

  @Post('logout')
  handleLogout(@Body() logoutDto: LogoutDto) {

  }

  @Post('refresh-token')
  handleRefreshToken(@Body() refreshTokenDto: CreateAuthDto) {

  }

  @Post('send-verification-code')
  handleSendVerificationCode(@Body() verificationCodeDto: CreateAuthDto) {

  }
}
