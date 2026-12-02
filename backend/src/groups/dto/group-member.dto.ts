import { Transform } from 'class-transformer';
import { IsEnum, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import { GroupMemberRole } from '../../../generated/prisma/enums';

export class GroupMemberDto {
  @Transform(({ value }) => (typeof value === 'string' ? value.trim() : value))
  @IsString()
  @IsNotEmpty()
  @MaxLength(30)
  username!: string;
}

export class UpdateGroupMemberRoleDto extends GroupMemberDto {
  @IsEnum(GroupMemberRole)
  role!: GroupMemberRole;
}
