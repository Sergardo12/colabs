import {
  IsNumber,
  IsString,
  IsUUID,
  IsOptional,
  Min,
  Max,
  IsNotEmpty,
  MaxLength
} from 'class-validator';
import { ApiProperty } from '@nestjs/swagger';
import { Transform } from 'class-transformer';

export class CreateServiceRequestDto {
  @ApiProperty({ example: -12.046 })
  @IsNumber()
  @Min(-90)
  @Max(90)
  lat!: number;

  @ApiProperty({ example: -77.042 })
  @IsNumber()
  @Min(-180)
  @Max(180)
  lng!: number;

  @ApiProperty({ example: 'Av. Larco 420, Miraflores' })
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsNotEmpty()
  @MaxLength(255)
  direction!: string;

  @ApiProperty({ example: 'uuid-de-occupation' })
  @IsUUID()
  occupationId!: string;

  @ApiProperty({
    example: 'Necesito instalar 3 tomacorrientes',
    required: false,
  })
  @Transform(({ value }: { value: unknown }) =>
    typeof value === 'string' ? value.trim() : value,
  )
  @IsString()
  @IsOptional()
  @MaxLength(1000)
  description?: string;

  @ApiProperty({ example: 'uuid-del-colaborador', required: false })
  @IsUUID()
  @IsOptional()
  profileColabId?: string;
}
