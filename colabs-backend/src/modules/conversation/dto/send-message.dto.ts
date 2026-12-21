import {
  IsString,
  IsOptional,
  IsNumber,
  IsEnum,
  Min,
  IsISO8601,
} from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';
import { IsFutureDate } from 'src/common/validators/is-future-date.validator';

export enum MessageType {
  TEXT = 'text',
  OFFER = 'offer',
}

export class SendMessageDto {
  @ApiProperty({ example: 'Hola, necesito instalar 3 tomacorrientes' })
  @IsString()
  content!: string;

  @ApiProperty({ enum: MessageType, default: MessageType.TEXT })
  @IsEnum(MessageType)
  @IsOptional()
  type?: MessageType = MessageType.TEXT;

  @ApiProperty({ example: 120.0, required: false })
  @IsNumber()
  @Min(1)
  @IsOptional()
  amount?: number;

  @ApiProperty({
    example: '2026-12-20T22:30:00.000Z',
    description: 'Fecha/hora programada del servicio (ISO 8601 UTC)',
    required: false,
  })
  @IsOptional()
  @IsISO8601()
  @IsFutureDate({ message: 'La fecha programada debe ser futura' })
  scheduledAt?: string;
}
