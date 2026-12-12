import { ApiProperty } from '@nestjs/swagger';
import { Transform } from 'class-transformer';
import { IsIn, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import type { DevicePlatform } from '../entities/device-token.entity';

const trim = ({ value }: { value: unknown }) =>
  typeof value === 'string' ? value.trim() : value;

export class UnregisterDeviceTokenDto {
  @ApiProperty({ example: 'fcm-token-del-dispositivo' })
  @Transform(trim)
  @IsString()
  @IsNotEmpty()
  @MaxLength(512)
  token!: string;
}

export class RegisterDeviceTokenDto extends UnregisterDeviceTokenDto {
  @ApiProperty({ enum: ['android', 'ios'] })
  @IsIn(['android', 'ios'])
  platform!: DevicePlatform;
}