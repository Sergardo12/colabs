import { IsISO8601, IsNumber, IsOptional, Min } from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';
import { IsFutureDate } from 'src/common/validators/is-future-date.validator';

export class SendQuoteDto {
  @ApiProperty({
    example: 150.0,
    description: 'Precio negociado de la cotización',
  })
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
