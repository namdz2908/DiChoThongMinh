import { Controller, Get, Post, Body, Patch, Param, Delete, UseGuards, Request } from '@nestjs/common';
import { AuthService } from './auth.service';
// import { LocalAuthGuard } from './passport/local-auth.guard';
// import { Public, ResponseMessage } from '@/decorators/customize';
import { RegisterDto, LoginDto, LogoutDto, RefreshTokenDto, SendVerificationCodeDto, VerifyEmailDto, ChangePasswordDto } from './dto/auth.dto';
// import { MailerService } from '@nestjs-modules/mailer';


@Controller('user')
export class AuthController {
  constructor(private readonly authService: AuthService) { }

  @Post('')
  handleRegister(@Body() registerDto: RegisterDto) {
    return this.authService.register(registerDto);
  }

  @Post('login')
  Login(@Request() req) {
    return this.authService.login(req.user);
  }

  @Post('logout')
  handleLogout(@Body() logoutDto: LogoutDto) {
    return this.authService.logout(logoutDto);
  }

  @Post('refresh-token')
  handleRefreshToken(@Body() refreshTokenDto: RefreshTokenDto) {
    return this.authService.refreshToken(refreshTokenDto);
  }

  @Post('send-verification-code')
  handleSendVerificationCode(@Body() verificationCodeDto: SendVerificationCodeDto) {
    return this.authService.sendVerificationCode(verificationCodeDto);
  }

  @Post('verify-email')
  handleVerifyEmail(@Body() verifyEmailDto: VerifyEmailDto) {
    return this.authService.verifyEmail(verifyEmailDto);
  }

  @Post('change-password')
  handleChangePassword(@Body() changePasswordDto: ChangePasswordDto) {
    return this.authService.changePassword(changePasswordDto);
  }
}
