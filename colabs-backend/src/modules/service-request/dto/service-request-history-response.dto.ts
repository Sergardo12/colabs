import { ApiProperty } from '@nestjs/swagger';
import { CancelledBy } from 'src/common/enums/cancelled-by.enum';
import { ServiceRequestStatus } from 'src/common/enums/service-request-status.enum';

export class ServiceRequestHistoryOccupationDto {
  @ApiProperty({ example: 'uuid-de-occupation' })
  id!: string;

  @ApiProperty({ example: 'Electricidad' })
  name!: string;

  @ApiProperty({
    example: 'https://cdn.colabs.app/occupations/electricidad.png',
    description: 'URL de la imagen de la ocupación, o cadena vacía',
  })
  image!: string;
}

export class ServiceRequestHistoryItemDto {
  @ApiProperty({ example: 'uuid-del-service-request' })
  id!: string;

  @ApiProperty({
    enum: [ServiceRequestStatus.COMPLETED, ServiceRequestStatus.CANCELLED],
    example: ServiceRequestStatus.COMPLETED,
  })
  status!: ServiceRequestStatus.COMPLETED | ServiceRequestStatus.CANCELLED;

  @ApiProperty({
    enum: ['demandante', 'colaborador'],
    description: 'Rol con el que el usuario autenticado ve este servicio',
  })
  viewerRole!: 'demandante' | 'colaborador';

  @ApiProperty({
    enum: CancelledBy,
    nullable: true,
    description:
      'Quién canceló el servicio. null si está completado, si es antiguo o si lo canceló el sistema.',
  })
  cancelledBy!: CancelledBy | null;

  @ApiProperty({ type: () => ServiceRequestHistoryOccupationDto })
  occupation!: ServiceRequestHistoryOccupationDto;

  @ApiProperty({ example: 'Av. Larco 420, Miraflores' })
  direction!: string;

  @ApiProperty({ example: 'Necesito instalar 3 tomacorrientes' })
  description!: string;

  @ApiProperty({
    example: 150.5,
    description:
      'Monto final (número). Completados: monto de la propuesta aceptada. Cancelados: 0.',
  })
  finalPrice!: number;

  @ApiProperty({
    example: '2026-01-24T02:50:00.000Z',
    description:
      'Fecha del historial en ISO 8601 UTC: completion_date/cancelled_at según estado, con fallback a creation_date.',
  })
  historyDate!: string;
}
