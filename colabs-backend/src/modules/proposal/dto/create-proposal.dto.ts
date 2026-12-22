import { IsUUID, IsNumber, Min, IsOptional, IsISO8601 } from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';
import { IsFutureDate } from 'src/common/validators/is-future-date.validator';

export class CreateProposalDto {
  @ApiProperty({ example: 'uuid-del-service-request' })
  @IsUUID()
  serviceRequestId!: string;

  @ApiProperty({ example: 150.0 })
  @IsNumber()
  @Min(1)
  amount!: number;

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
