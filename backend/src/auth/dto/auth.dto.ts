import { IsNotEmpty, IsOptional, IsString } from "class-validator";

export class RegisterDto {
    @IsNotEmpty({ message: 'email không được để trống' })
    email!: string;

    @IsNotEmpty({ message: 'password không được để trống' })
    password!: string;

    @IsOptional()
    name?: string;
}

export class LoginDto {
    @IsNotEmpty({ message: 'email không được để trống' })
    email!: string;

    @IsNotEmpty({ message: 'password không được để trống' })
    password!: string;
}

export class LogoutDto {
    @IsString()
    @IsNotEmpty()
    refreshToken!: string;
}

export class RefreshTokenDto {
    @IsString()
    @IsNotEmpty()
    refreshToken!: string;
}

export class SendVerificationCodeDto {
    @IsString()
    @IsNotEmpty()
    email!: string;
}

export class VerifyEmailDto {
    @IsString()
    @IsNotEmpty()
    email!: string;
}

export class ChangePasswordDto {
    @IsString()
    @IsNotEmpty()
    email!: string;

    @IsNotEmpty()
    newPassword!: string;
}