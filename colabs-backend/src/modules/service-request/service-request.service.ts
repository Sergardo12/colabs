import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  ConflictException,
  BadRequestException
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { IsNull, QueryFailedError, Repository } from 'typeorm';
import { ServiceRequest } from './entities/service-request.entity';
import { ProfileColab } from '../profile-colab/entities/profile-colab.entity';
import { User } from '../users/entities/user.entity';
import { Occupation } from '../occupation/entities/occupation.entity';
import { Conversation } from '../conversation/entities/conversation.entity';
import { Message } from '../message/entities/message.entity';
import { Proposal } from '../proposal/entities/proposal.entity';
import { MessageType } from '../conversation/dto/send-message.dto';
import { RedisService } from '../../common/services/redis.service';
import { CollabsGateway } from '../gateway/colabs.gateway';
import { CreateServiceRequestDto } from './dto/create-service-request.dto';
import { UpdateServiceRequestStatusDto } from './dto/update-service-request-status.dto';
import { ServiceRequestStatus } from 'src/common/enums/service-request-status.enum';
import { ProposalStatus } from 'src/common/enums/proposal-status.enum';
import { CancelledBy } from 'src/common/enums/cancelled-by.enum';
import { NotificationService } from '../notification/notification.service';
import { toColabPublicView, toUserPublicView } from '../profile-colab/mappers/colab-public.mapper';
import { ServiceRequestHistoryItemDto } from './dto/service-request-history-response.dto';
import { offsetLocation } from 'src/common/utils/approximate-location.util';
import { addAvgRatingSelect, ratingsByColabId } from '../profile-colab/helpers/avg-rating.helper';

interface HistoryRow {
  id: string;
  status: string;
  user_id: string;
  direction: string | null;
  description: string | null;
  creation_date: Date | string;
  completion_date: Date | string | null;
  cancelled_at: Date | string | null;
  cancelled_by: string | null;
  occupation_id: string;
  occupation_name: string;
  occupation_image: string | null;
  accepted_amount: string | number | null;
}

// Ganador del servicio: propuesta aceptada (Flujos A y C) o conversación de post aceptada (Flujo B).
const WINNER_CONDITION = `(
  EXISTS (
    SELECT 1
    FROM proposals wp
    WHERE wp.service_request_id = sr.id
      AND wp.profile_colab_id = :winnerColabId
      AND wp.status = :winnerAccepted
  )
  OR EXISTS (
    SELECT 1
    FROM conversations wc
    WHERE wc.service_request_id = sr.id
      AND wc.post_id IS NOT NULL
      AND wc.profile_colab_id = :winnerColabId
      AND wc.status = 'accepted'
  )
)`;

@Injectable()
export class ServiceRequestService {
  constructor(
    @InjectRepository(ServiceRequest)
    private serviceRequestRepository: Repository<ServiceRequest>,

    @InjectRepository(ProfileColab)
    private profileColabRepository: Repository<ProfileColab>,

    @InjectRepository(User)
    private userRepository: Repository<User>,

    @InjectRepository(Occupation)
    private occupationRepository: Repository<Occupation>,

    @InjectRepository(Conversation)
    private conversationRepository: Repository<Conversation>,

    @InjectRepository(Message)
    private messageRepository: Repository<Message>,

    @InjectRepository(Proposal)
    private proposalRepository: Repository<Proposal>,

    private notificationService: NotificationService,
    private redisService: RedisService,
    private collabsGateway: CollabsGateway,
  ) {}

  // Crea la solicitud en pending y la distribuye: Flujo C (directa) si viene profileColabId, o Flujo A (colaboradores cercanos a 5 km) si no.
  async create(userId: string, dto: CreateServiceRequestDto) {
    // Flujo C: el colaborador destino se valida ANTES de guardar nada
    let targetColab: ProfileColab | null = null;
    if (dto.profileColabId) {
      targetColab = await this.profileColabRepository.findOne({
        where: { id: dto.profileColabId },
        relations: ['user', 'occupations'],
      });

      if (
        !targetColab ||
        targetColab.status !== 'active' ||
        targetColab.user.status !== 'active'
      ) {
        throw new NotFoundException('Colaborador no encontrado');
      }

      if (targetColab.userId === userId) {
        throw new BadRequestException(
          'No puedes enviarte una solicitud a ti mismo',
        );
      }

      if (!targetColab.occupations.some((o) => o.id === dto.occupationId)) {
        throw new BadRequestException('El colaborador no ofrece esta ocupación');
      }
    }

    // Ubicación aproximada: es la que ven los colaboradores antes de ser elegidos
    const approx = offsetLocation(dto.lat, dto.lng);

    // La fila y su ubicación se guardan en una sola transacción
    const saved = await this.serviceRequestRepository.manager.transaction(
      async (manager) => {
        const repo = manager.getRepository(ServiceRequest);

        const entity = await repo.save(
          repo.create({
            userId,
            occupationId: dto.occupationId,
            direction: dto.direction,
            description: dto.description,
            profileColabId: dto.profileColabId,
            status: ServiceRequestStatus.PENDING,
          }),
        );

        // TypeORM no permite asignar funciones PostGIS en save(): la fila se inserta y luego se fija location con un UPDATE parametrizado.
        await repo
          .createQueryBuilder()
          .update(ServiceRequest)
          .set({
            location: () => 'ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)',
            approxLocation: () =>
              'ST_SetSRID(ST_MakePoint(:approxLng, :approxLat), 4326)',
          })
          .setParameters({
            lng: dto.lng,
            lat: dto.lat,
            approxLng: approx.lng,
            approxLat: approx.lat,
          })
          .where('id = :id', { id: entity.id })
          .execute();

        return entity;
      },
    );

    // Flujo C — solicitud directa a un colaborador específico
    if (targetColab) {
      // WebSocket solo a ese colaborador (por su userId, no por el id del perfil)
       this.collabsGateway.emitNewServiceRequest([targetColab.userId], {
        id: saved.id,
        occupationId: saved.occupationId,
        description: saved.description,
        lat: approx.lat,
        lng: approx.lng,
      });

      const occupationName =
        targetColab.occupations.find((o) => o.id === dto.occupationId)?.name ??
        'Servicio';

      // Notificación persistente solo a ese colaborador
      await this.notificationService.notify({
        userId: targetColab.userId,
        type: 'service_request_new',
        title: `Solicitud directa: ${occupationName}`,
        body: saved.description ?? 'Revisa los detalles de la solicitud',
        entityType: 'service_request',
        entityId: saved.id,
      });

      return this.serviceRequestRepository.findOne({
        where: { id: saved.id },
        relations: ['occupation'],
      });
    }

    // Flujo A — solicitud a colaboradores cercanos
    await this.notifyNearbyRequest(saved, approx.lat, approx.lng);

    return this.serviceRequestRepository.findOne({
      where: { id: saved.id },
      relations: ['occupation'],
    });
  }

  /**
   * Emite la nueva solicitud a colaboradores cercanos (WebSocket + Redis)
   * y crea notificaciones persistentes para esos mismos colaboradores.
   * Usado tanto al crear una solicitud como al reabrir una cancelada.
   */
  private async notifyNearbyRequest(
    saved: ServiceRequest,
    lat: number,
    lng: number,
  ) {
    const nearbyCollaborators = await this.redisService.findNearbyCollaborators(
      saved.occupationId,
    );

    // Filtra los colaboradores que están a menos de 5km y no son el mismo usuario que creó la solicitud
    const recipients = nearbyCollaborators.filter((colab) => {
      if (colab.userId === saved.userId) return false;
      return this.haversineDistance(lat, lng, colab.lat, colab.lng) <= 5;
    });

    if (recipients.length === 0) return;

    this.collabsGateway.emitNewServiceRequest(
      recipients.map((colab) => colab.userId),
      {
        id: saved.id,
        occupationId: saved.occupationId,
        description: saved.description,
        lat,
        lng,
      },
    );

    const occupation = await this.occupationRepository.findOne({
      where: { id: saved.occupationId },
    });

    const occupationName = occupation?.name ?? 'Servicio';
    const notifications = recipients.map((recipient) =>
      this.notificationService.notify({
        userId: recipient.userId,
        type: 'service_request_new',
        title: `Nueva solicitud: ${occupationName}`,
        body: saved.description ?? 'Revisa los detalles de la solicitud',
        entityType: 'service_request',
        entityId: saved.id,
      }),
    );

    // Procesar en lotes para evitar saturar la conexión
    for (let i = 0; i < notifications.length; i += 50) {
      await Promise.allSettled(notifications.slice(i, i + 50));
    }
  }

  // Tablero del colaborador: solicitudes pending a 5 km de su ubicación en Redis, más los trabajos en los que fue elegido.
  async findNearby(userId: string) {
    // Obtener ubicación del colaborador desde Redis
    const location = await this.redisService.getCollaboratorLocation(userId);

    if (!location) {
      throw new ForbiddenException(
        'Debes activar tu disponibilidad antes de ver solicitudes cercanas',
      );
    }

    // Buscar perfil del colaborador para saber sus ocupaciones
    const profile = await this.profileColabRepository.findOne({
      where: { userId },
      relations: ['occupations'],
    });

    if (!profile) {
      throw new ForbiddenException('No tienes perfil de colaborador');
    }

    const occupationIds = profile.occupations.map((o) => o.id);

    // Buscar solicitudes pending en PostgreSQL de la ocupación del colaborador:
    // - Dentro de un radio de 5km (PostGIS ST_DWithin sobre la columna geography)
    // - Excluye auto-solicitudes del propio colaborador (igual que en notificaciones)
    const requests = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .where('sr.status = :status', { status: ServiceRequestStatus.PENDING })
      .andWhere('sr.userId != :userId', { userId })
      .andWhere(
        `(
          (
            sr.profile_colab_id IS NULL
            AND sr.occupation_id IN (:...occupationIds)
            AND ST_DWithin(
              sr.approx_location,
              ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
              5000
            )
          )
          OR sr.profile_colab_id = :profileColabId
        )`,
        {
          occupationIds,
          lat: location.lat,
          lng: location.lng,
          profileColabId: profile.id,
        },
      )
      .andWhere(
        `NOT EXISTS (
          SELECT 1
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.profile_colab_id = :profileColabId
        )`,
      )
      // Abiertas: misma ocupación y a menos de 5 km (sobre la ubicación aproximada). Directas (Flujo C): solo el colaborador elegido, sin radio.
      .addSelect(
        `ST_Distance(
          sr.approx_location,
          ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
        )`,
        'distance',
      )
      .addSelect('sr.approxLocation')
      .leftJoinAndSelect('sr.occupation', 'occupation')
      .leftJoinAndSelect('sr.user', 'user')
      .orderBy('sr.creationDate', 'DESC')
      .getRawAndEntities();

    // Solicitudes accepted/en proceso/completadas en las que este
    // colaborador fue elegido (radio/ocupación libre). Solo apps con
    // propuesta aceptada: tanto Flow A (aceptada vía card o vía chat) —
    // el Flow B crea SR sin propuesta, así que queda correctamente
    // excluido. Las completadas quedan visibles como historial del
    // ganador y se hunden al final del tablero (ver return).
    const acceptedRaw = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .andWhere('sr.status IN (:...statuses)', {
        statuses: [
          ServiceRequestStatus.ACCEPTED,
          ServiceRequestStatus.IN_PROGRESS,
          ServiceRequestStatus.COMPLETED,
        ],
      })
      .andWhere(
        `EXISTS (
          SELECT 1
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.profile_colab_id = :profileColabId
            AND p.status = 'accepted'
        )`,
        { profileColabId: profile.id },
      )
      .addSelect(
        `ST_Distance(
          sr.location,
          ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
        )`,
        'distance',
      )
      .leftJoinAndSelect('sr.occupation', 'occupation')
      .leftJoinAndSelect('sr.user', 'user')
      .leftJoinAndSelect(
        'sr.proposals',
        'proposals',
        'proposals.status = :acceptedStatus',
        { acceptedStatus: ProposalStatus.ACCEPTED },
      )
      .leftJoinAndSelect('proposals.profileColab', 'proposalColab')
      .leftJoinAndSelect('proposalColab.user', 'proposalUser')
      .orderBy('sr.acceptanceDate', 'DESC')
      .setParameters({ lat: location.lat, lng: location.lng })
      .getRawAndEntities();

    const toView = (r: ServiceRequest, distanceMeters: number) => ({
      ...r,
      user: toUserPublicView(r.user),
      proposals: r.proposals?.map((p) => ({
        ...p,
        profileColab: toColabPublicView(p.profileColab),
      })),
      distanceKm: Number(distanceMeters) / 1000,
    });

      const pending = requests.entities.map((r, i) => {
      const { approxLocation, ...rest } = r;
      return {
        ...toView(rest as ServiceRequest, requests.raw[i].distance),
        // Antes de ser elegido, el colaborador solo ve la ubicación aproximada y no la dirección
        direction: null,
        location: approxLocation ?? null,
      };
    });
    const accepted = acceptedRaw.entities.map((r, i) =>
      toView(r, acceptedRaw.raw[i].distance),
    );

    // Trabajo activo primero, pendientes después y completadas al fondo
    // del tablero (historial del colaborador, sin ocupar el foco).
    const active = accepted.filter(
      (r) => r.status !== ServiceRequestStatus.COMPLETED,
    );
    const completed = accepted.filter(
      (r) => r.status === ServiceRequestStatus.COMPLETED,
    );

       return [...active, ...pending, ...completed];
  }

  // Solicitudes del demandante con sus propuestas (colaboradores en vista pública), el contador de pendientes y si ya fue reabierta.
  async findMyRequests(userId: string) {
    const requests = await this.serviceRequestRepository.find({
      where: { userId },
      relations: [
        'occupation',
        'proposals',
        'proposals.profileColab',
        'proposals.profileColab.user',
      ],
      order: { creationDate: 'DESC' },
    });

    // Ids de solicitudes que ya generaron una reapertura. Una solicitud
    // cancelada solo puede reabrirse una vez.
    const reopenedSourceIds = new Set(
      requests
        .map((request) => request.reopenedFromId)
        .filter((id): id is string => Boolean(id)),
    );

    const profileColabIds = [
      ...new Set(
        requests.flatMap((request) =>
          (request.proposals ?? [])
            .map((proposal) => proposal.profileColabId ?? proposal.profileColab?.id)
            .filter((id): id is string => Boolean(id)),
        ),
      ),
    ];

    let ratings = new Map<string, number>();
    if (profileColabIds.length > 0) {
      const qb = this.profileColabRepository
        .createQueryBuilder('profileColab')
        .where('profileColab.id IN (:...profileColabIds)', { profileColabIds });

      addAvgRatingSelect(qb, 'profileColab');
      const raw = await qb.getRawMany();
      ratings = ratingsByColabId(raw, 'profileColab');
    }

    // Añade el número de propuestas/cotizaciones pendientes recibidas por solicitud
    return requests.map(({ proposals, ...request }) => ({
      ...request,
      proposals: proposals?.map((proposal) => ({
        ...proposal,
        profileColab: proposal.profileColab
          ? {
              ...toColabPublicView(proposal.profileColab),
              averageRating: ratings.get(proposal.profileColabId ?? proposal.profileColab?.id) ?? 0,
            }
          : undefined,
      })),
      proposalsCount:
        proposals?.filter((p) => p.status === ProposalStatus.PENDING).length ?? 0,
      hasBeenReopened: reopenedSourceIds.has(request.id),
    }));
  }

  /**
   * Historial de servicios completados y cancelados del usuario autenticado.
   * Una sola lista mezclada (sin paginación) con joins/query builder para
   * evitar N+1.
   *
   * - Demandante: solicitudes propias (incluye canceladas sin ganador).
   * - Colaborador: solicitudes donde fue el ganador (propuesta aceptada o
   *   conversación de post aceptada). Los cancelados sin ganador no aparecen aquí.
   * - Si cumple ambas, prevalece 'demandante'.
   * - Se excluye el Flujo B: conversación vinculada con post_id no nulo.
   */
  async findHistory(userId: string): Promise<ServiceRequestHistoryItemDto[]> {
    const profile = await this.profileColabRepository.findOne({
      where: { userId },
    });

    const qb = this.serviceRequestRepository
      .createQueryBuilder('sr')
      .innerJoin('sr.occupation', 'occupation')
      .select('sr.id', 'id')
      .addSelect('sr.status', 'status')
      .addSelect('sr.userId', 'user_id')
      .addSelect('sr.direction', 'direction')
      .addSelect('sr.description', 'description')
      .addSelect('sr.creationDate', 'creation_date')
      .addSelect('sr.completionDate', 'completion_date')
      .addSelect('sr.cancelledAt', 'cancelled_at')
      .addSelect('sr.cancelledBy', 'cancelled_by')
      .addSelect('occupation.id', 'occupation_id')
      .addSelect('occupation.name', 'occupation_name')
      .addSelect('occupation.image', 'occupation_image')
      .addSelect(
        `(SELECT p.amount
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.status = :acceptedStatus
          ORDER BY p.created_at DESC
          LIMIT 1)`,
        'accepted_amount',
      )
      .where('sr.status IN (:...historyStatuses)', {
        historyStatuses: [
          ServiceRequestStatus.COMPLETED,
          ServiceRequestStatus.CANCELLED,
        ],
      })
      .andWhere(
        `NOT EXISTS (
          SELECT 1
          FROM conversations flowBConversation
          WHERE flowBConversation.service_request_id = sr.id
            AND flowBConversation.post_id IS NOT NULL
        )`,
      )
      .setParameter('acceptedStatus', ProposalStatus.ACCEPTED);

    if (profile) {
      qb.andWhere(`(sr.user_id = :userId OR ${WINNER_CONDITION})`, {
        userId,
        winnerColabId: profile.id,
        winnerAccepted: ProposalStatus.ACCEPTED,
      });
    } else {
      qb.andWhere('sr.user_id = :userId', { userId });
    }

    const rows = await qb.getRawMany<HistoryRow>();

    const items = rows.map((row) => {
      const isCompleted =
        row.status === (ServiceRequestStatus.COMPLETED as string);
      const dateSource = isCompleted ? row.completion_date : row.cancelled_at;
      const historyDate = new Date(dateSource ?? row.creation_date);

      return {
        sortTime: historyDate.getTime(),
        item: {
          id: row.id,
          status: row.status as
            | ServiceRequestStatus.COMPLETED
            | ServiceRequestStatus.CANCELLED,
          viewerRole: row.user_id === userId ? 'demandante' : 'colaborador',
          cancelledBy: isCompleted
            ? null
            : ((row.cancelled_by as CancelledBy | null) ?? null),
          occupation: {
            id: row.occupation_id,
            name: row.occupation_name,
            image: row.occupation_image ?? '',
          },
          direction: row.direction ?? '',
          description: row.description ?? '',
          finalPrice: isCompleted ? Number(row.accepted_amount ?? 0) : 0,
          historyDate: historyDate.toISOString(),
        } satisfies ServiceRequestHistoryItemDto,
      };
    });

    items.sort((a, b) =>
      a.sortTime !== b.sortTime
        ? b.sortTime - a.sortTime
        : a.item.id.localeCompare(b.item.id),
    );

    return items.map(({ item }) => item);
  }

  // Detalle de una solicitud. El dueño y el ganador ven los datos exactos; otro colaborador accede solo si participa o si la solicitud abierta le corresponde, y sin dirección exacta; el resto recibe 404.
  async findOne(id: string, userId: string) {
    const request = await this.serviceRequestRepository.findOne({
      where: { id },
      relations: [
        'occupation',
        'proposals',
        'proposals.profileColab',
        'proposals.profileColab.user',
      ],
    });

    // Se responde 404 (no 403) para no confirmar que la solicitud existe
    if (!request) throw new NotFoundException('Solicitud no encontrada');

    // Dueño: vista completa
    if (request.userId === userId) {
      return {
        ...request,
        proposals: request.proposals?.map((proposal) => ({
          ...proposal,
          profileColab: proposal.profileColab
            ? toColabPublicView(proposal.profileColab)
            : undefined,
        })),
      };
    }

    const profile = await this.profileColabRepository.findOne({
      where: { userId, status: 'active' },
      relations: ['occupations'],
    });

    if (!profile) throw new NotFoundException('Solicitud no encontrada');

    const location = await this.redisService.getCollaboratorLocation(userId);
    const distanceKm = location
      ? await this.distanceKmTo(id, location.lat, location.lng)
      : null;

    const isWinner = await this.isWinner(id, profile.id);
    const isTarget = request.profileColabId === profile.id;
    const hasProposal =
      request.proposals?.some((p) => p.profileColabId === profile.id) ?? false;
    // Solicitud abierta (Flujo A): misma ocupación y a menos de 5 km mientras siga pending
    const isOpenNearby =
      !request.profileColabId &&
      request.status === ServiceRequestStatus.PENDING &&
      profile.occupations.some((o) => o.id === request.occupationId) &&
      distanceKm !== null &&
      distanceKm <= 5;

    if (!isWinner && !isTarget && !hasProposal && !isOpenNearby) {
      throw new NotFoundException('Solicitud no encontrada');
    }

    const requester = await this.userRepository.findOne({
      where: { id: request.userId },
    });
    const { proposals, ...rest } = request;

    return {
      ...rest,
      // Solo el ganador ve la dirección y la ubicación exactas
      ...(isWinner
        ? {}
        : { direction: null, location: await this.approxPointOf(id) }),
      user: requester ? toUserPublicView(requester) : null,
      // Cada colaborador solo ve sus propias cotizaciones
      proposals: (proposals ?? [])
        .filter((p) => p.profileColabId === profile.id)
        .map((proposal) => ({
          ...proposal,
          profileColab: toColabPublicView(proposal.profileColab),
        })),
      distanceKm,
    };
  }

    // Cambia el estado de una solicitud (solo el dueño). El único cambio manual permitido es cancelar, que reutiliza cancel() para cerrar chats, rechazar propuestas y notificar.
  async updateStatus(
    id: string,
    userId: string,
    dto: UpdateServiceRequestStatusDto,
  ) {
    const request = await this.serviceRequestRepository.findOne({
      where: { id },
    });

    if (!request) throw new NotFoundException('Solicitud no encontrada');

    // Solo el dueño de la solicitud puede cambiar el estado
    if (request.userId !== userId) {
      throw new ForbiddenException(
        'No tienes permiso para modificar esta solicitud',
      );
    }

    if (dto.status !== ServiceRequestStatus.CANCELLED) {
      throw new BadRequestException(
        'El estado solo cambia con las acciones de iniciar, completar o cancelar el servicio',
      );
    }

    return this.cancel(id, userId);
  }

  // Inicia el trabajo (accepted → in_progress) — exclusivo del colaborador
  // cuya propuesta fue aceptada por el demandante.
  async startWork(id: string, userId: string) {
    const profile = await this.profileColabRepository.findOne({
      where: { userId },
    });

    if (!profile) {
      throw new ForbiddenException(
        'Solo los colaboradores pueden iniciar el trabajo',
      );
    }

    const request = await this.serviceRequestRepository.findOne({
      where: { id },
    });

    if (!request) throw new NotFoundException('Solicitud no encontrada');

    if (request.status !== ServiceRequestStatus.ACCEPTED) {
      throw new ForbiddenException('Esta solicitud no está en estado aceptado');
    }

    // Solo el colaborador ganador puede iniciar el trabajo
    if (!(await this.isWinner(id, profile.id))) {
      throw new ForbiddenException(
        'Solo el colaborador cuya propuesta fue aceptada puede iniciar el trabajo',
      );
    }

    request.status = ServiceRequestStatus.IN_PROGRESS;
    return this.serviceRequestRepository.save(request);
  }

  // Completa el trabajo (in_progress → completed) — exclusivo del mismo
  // colaborador ganador que inició el trabajo (mismo guard que startWork;
  // el estado in_progress garantiza que la secuencia del Flujo A ya pasó
  // por pending → accepted).
  async completeWork(id: string, userId: string) {
    const profile = await this.profileColabRepository.findOne({
      where: { userId },
    });

    if (!profile) {
      throw new ForbiddenException(
        'Solo los colaboradores pueden finalizar el servicio',
      );
    }

    const request = await this.serviceRequestRepository.findOne({
      where: { id },
    });

    if (!request) throw new NotFoundException('Solicitud no encontrada');

    if (request.status !== ServiceRequestStatus.IN_PROGRESS) {
      throw new ForbiddenException(
        'Esta solicitud no está en estado en proceso',
      );
    }
  // Solo el colaborador ganador puede finalizar
    if (!(await this.isWinner(id, profile.id))) {
      throw new ForbiddenException(
        'Solo el colaborador cuya propuesta fue aceptada puede finalizar el servicio',
      );
    }
    request.status = ServiceRequestStatus.COMPLETED;
    request.completionDate = new Date();
    const saved = await this.serviceRequestRepository.save(request);

    // Mensaje de sistema + cierre del canal de la solicitud (Flow A):
    // la conversación se lista igual (sin filtro de estado en el chat),
    // solo se bloquean nuevos envíos con un 403 'conversación cerrada'.
    const conversation = await this.conversationRepository.findOne({
      where: { serviceRequestId: saved.id, postId: IsNull() },
    });

    if (conversation) {
      const systemMessage = this.messageRepository.create({
        conversationId: conversation.id,
        senderId: userId,
        content: 'Servicio completado. El trabajo ha finalizado.',
        type: MessageType.TEXT,
        isRead: false,
      });
      const savedMessage = await this.messageRepository.save(systemMessage);

      conversation.status = 'closed';
      await this.conversationRepository.save(conversation);

      this.collabsGateway.emitNewMessage(conversation.id, savedMessage);
    }

    // Notifica al demandante (patrón igual a proposal.service)
    const colabUser = await this.userRepository.findOne({
      where: { id: userId },
    });
    const colabName = colabUser
      ? `${colabUser.name} ${colabUser.lastName}`.trim()
      : 'Tu colaborador';

    const notification = await this.notificationService.notify({
      userId: request.userId,
      type: 'service_completed',
      title: 'Servicio completado',
      body: `${colabName} completó tu solicitud. Ya puedes calificar el servicio.`,
      entityType: 'service_request',
      entityId: saved.id,
    });

    this.collabsGateway.emitNewNotification(request.userId, {
      id: notification.id,
      userId: notification.userId,
      type: notification.type,
      title: notification.title,
      body: notification.body,
      entityType: notification.entityType,
      entityId: notification.entityId,
      isRead: notification.isRead,
      creationDate: notification.creationDate,
    });

    return saved;
  }

  // Cancela un servicio pendiente o aceptado. En pending solo puede hacerlo
  // el demandante dueño; en accepted también el colaborador ganador. Cierra
  // todos los chats del servicio y notifica a las contrapartes.
  async cancel(id: string, userId: string) {
    const request = await this.serviceRequestRepository.findOne({
      where: { id },
    });

    if (!request) throw new NotFoundException('Solicitud no encontrada');

    const isOwner = request.userId === userId;

    let isWinner = false;
    if (!isOwner) {
      const profile = await this.profileColabRepository.findOne({
        where: { userId },
      });

      if (profile) {
        isWinner = await this.isWinner(id, profile.id);
      }
    }
    if (!isOwner && !isWinner) {
      throw new ForbiddenException(
        'No tienes permiso para cancelar esta solicitud',
      );
    }

    const cancellableStatuses: string[] = [
      ServiceRequestStatus.PENDING,
      ServiceRequestStatus.ACCEPTED,
    ];

    if (!cancellableStatuses.includes(request.status)) {
      throw new ForbiddenException(
        'Solo se puede cancelar un servicio pendiente o aceptado',
      );
    }

    request.status = ServiceRequestStatus.CANCELLED;
    request.cancelledBy = isOwner
      ? CancelledBy.DEMANDANTE
      : CancelledBy.COLABORADOR;
    request.cancelledAt = new Date();
    const saved = await this.serviceRequestRepository.save(request);

    await this.proposalRepository.update(
      {
        serviceRequestId: saved.id,
        status: ProposalStatus.PENDING,
      },
      {
        status: ProposalStatus.REJECTED,
      },
    );

    // Cierra todos los chats asociados (solo Flujo A: conversación sin post).
    // Una solicitud pendiente puede tener una conversación por propuesta.
    const conversations = await this.conversationRepository.find({
      where: { serviceRequestId: saved.id, postId: IsNull() },
      relations: ['profileColab'],
    });

    for (const conversation of conversations) {
      const systemMessage = this.messageRepository.create({
        conversationId: conversation.id,
        senderId: userId,
        content: 'Servicio cancelado. El chat queda en solo lectura.',
        type: MessageType.TEXT,
        isRead: false,
      });
      const savedMessage = await this.messageRepository.save(systemMessage);

      conversation.status = 'closed';
      await this.conversationRepository.save(conversation);

      this.collabsGateway.emitNewMessage(conversation.id, savedMessage);
    }

    // Notifica a todos los colaboradores con chat si cancela el dueño, o al
    // demandante si cancela el colaborador ganador.
    const counterpartUserIds = new Set<string>();

    if (isOwner) {
      for (const conversation of conversations) {
        const counterpartUserId = conversation.profileColab?.userId;
        if (counterpartUserId) counterpartUserIds.add(counterpartUserId);
      }
      // Solicitud directa cancelada antes de que haya chat: se avisa igual al colaborador elegido
      if (request.profileColabId) {
        const target = await this.profileColabRepository.findOne({
          where: { id: request.profileColabId },
        });
        if (target) counterpartUserIds.add(target.userId);
      }
    } else {
      counterpartUserIds.add(request.userId);
    }

    for (const counterpartUserId of counterpartUserIds) {
      if (counterpartUserId === userId) continue;

      const notification = await this.notificationService.notify({
        userId: counterpartUserId,
        type: 'service_cancelled',
        title: 'Servicio cancelado',
        body: isOwner
          ? 'El solicitante canceló el servicio.'
          : 'El colaborador canceló el servicio.',
        entityType: 'service_request',
        entityId: saved.id,
      });

      this.collabsGateway.emitNewNotification(counterpartUserId, {
        id: notification.id,
        userId: notification.userId,
        type: notification.type,
        title: notification.title,
        body: notification.body,
        entityType: notification.entityType,
        entityId: notification.entityId,
        isRead: notification.isRead,
        creationDate: notification.creationDate,
      });
    }

    return saved;
  }

  /**
   * Servicios cancelados del usuario autenticado que tuvieron colaborador
   * ganador, es decir, con una propuesta aceptada (Flujos A y C).
   * Se excluyen los cancelados sin ganador (por ejemplo, una solicitud
   * directa cancelada antes de que el colaborador fuera elegido) y los que
   * ya tienen reporte.
   */
  async findCancelledWithColab(userId: string, search?: string) {
    const qb = this.serviceRequestRepository
      .createQueryBuilder('sr')
      .leftJoinAndSelect('sr.occupation', 'occupation')
      .leftJoinAndSelect(
        'sr.proposals',
        'winnerProposal',
        'winnerProposal.status = :acceptedStatus',
        { acceptedStatus: ProposalStatus.ACCEPTED },
      )
      .where('sr.userId = :userId', { userId })
      .andWhere('sr.status = :status', {
        status: ServiceRequestStatus.CANCELLED,
      })
     .andWhere(
        `EXISTS (
          SELECT 1
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.status = :acceptedStatus
        )`,
        { acceptedStatus: ProposalStatus.ACCEPTED },
      ).andWhere(`
        NOT EXISTS (
          SELECT 1
          FROM reports r
          WHERE r.service_request_id = sr.id
        )
      `);

    const term = search?.trim();
    if (term) {
      qb.andWhere(
        '(occupation.name ILIKE :search OR sr.description ILIKE :search)',
        { search: `%${term}%` },
      );
    }

    const requests = await qb.orderBy('sr.creationDate', 'DESC').getMany();

    return requests.flatMap((request) => {
       const winnerProfileColabId = request.proposals?.find(
        (proposal) => proposal.status === (ProposalStatus.ACCEPTED as string),
      )?.profileColabId;

      if (!winnerProfileColabId) return [];

      return [
        {
          id: request.id,
          description: request.description ?? '',
          profileColabId: winnerProfileColabId,
          occupation: {
            id: request.occupation?.id ?? request.occupationId,
            name: request.occupation?.name ?? '',
            image: request.occupation?.image ?? null,
          },
        },
      ];
    });
  }

  // Vuelve a abrir un servicio cancelado creando uno nuevo en pending.
  // Clona occupation, location, direction y description; no copia
  // profileColabId, propuestas, conversación ni historial.
  async reload(id: string, userId: string) {
    const source = await this.serviceRequestRepository.findOne({
      where: { id },
    });

    if (!source) throw new NotFoundException('Solicitud no encontrada');

    if (source.userId !== userId) {
      throw new ForbiddenException(
        'No tienes permiso para volver a abrir esta solicitud',
      );
    }

    if (source.status !== ServiceRequestStatus.CANCELLED) {
      throw new ForbiddenException(
        'Solo se puede volver a abrir un servicio cancelado',
      );
    }

    const alreadyReopened = await this.serviceRequestRepository.findOne({
      where: { reopenedFromId: id },
    });
    if (alreadyReopened) {
      throw new ConflictException('Esta solicitud ya fue reabierta');
    }

    // Coordenadas aproximadas del servicio original (pueden ser null en Flujo B)
    const coords = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .select('ST_X(sr.approx_location::geometry)', 'lng')
      .addSelect('ST_Y(sr.approx_location::geometry)', 'lat')
      .where('sr.id = :id', { id })
      .getRawOne();

    const lat = coords?.lat != null ? Number(coords.lat) : null;
    const lng = coords?.lng != null ? Number(coords.lng) : null;
    const hasLocation =
      lat !== null &&
      lng !== null &&
      Number.isFinite(lat) &&
      Number.isFinite(lng);

    const clone = this.serviceRequestRepository.create({
      userId,
      occupationId: source.occupationId,
      direction: source.direction,
      description: source.description,
      status: ServiceRequestStatus.PENDING,
      reopenedFromId: id,
    });

    let saved: ServiceRequest;
    try {
      saved = await this.serviceRequestRepository.save(clone);
    } catch (error) {
      if (error instanceof QueryFailedError) {
        const driverError = error.driverError as { code?: string } | undefined;
        if (driverError?.code === '23505') {
          throw new ConflictException('Esta solicitud ya fue reabierta');
        }
      }
      throw error;
    }

    if (hasLocation) {
      // Copia la ubicación PostGIS exacta del servicio original
      await this.serviceRequestRepository
        .createQueryBuilder()
        .update(ServiceRequest)
        .set({
          location: () =>
            '(SELECT location FROM service_requests WHERE id = :sourceId)',
          approxLocation: () =>
            '(SELECT approx_location FROM service_requests WHERE id = :sourceId)',
        })
        .setParameters({ sourceId: id })
        .where('id = :id', { id: saved.id })
        .execute();

      await this.notifyNearbyRequest(saved, lat, lng);
    }

    return this.serviceRequestRepository.findOne({
      where: { id: saved.id },
      relations: ['occupation'],
    });
  }

  // Indica si el colaborador es el ganador del servicio (misma regla para todos los flujos).
  private async isWinner(
    serviceRequestId: string,
    profileColabId: string,
  ): Promise<boolean> {
    const count = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .where('sr.id = :id', { id: serviceRequestId })
      .andWhere(WINNER_CONDITION, {
        winnerColabId: profileColabId,
        winnerAccepted: ProposalStatus.ACCEPTED,
      })
      .getCount();

    return count > 0;
  }

   // Punto aproximado de la solicitud en el mismo formato GeoJSON que location; null si no tiene.
  private async approxPointOf(serviceRequestId: string) {
    const row = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .select('ST_X(sr.approx_location::geometry)', 'lng')
      .addSelect('ST_Y(sr.approx_location::geometry)', 'lat')
      .where('sr.id = :id', { id: serviceRequestId })
      .getRawOne();

    return row?.lng != null && row?.lat != null
      ? { type: 'Point', coordinates: [Number(row.lng), Number(row.lat)] }
      : null;
  }

  // Distancia en km entre el punto aproximado de una solicitud y un punto dado (PostGIS); null si no tiene ubicación.
  private async distanceKmTo(
    serviceRequestId: string,
    lat: number,
    lng: number,
  ): Promise<number | null> {
    const row = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .select(
        `ST_Distance(
          sr.approx_location,
          ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
        )`,
        'distance',
      )
      .where('sr.id = :id', { id: serviceRequestId })
      .setParameters({ lat, lng })
      .getRawOne();

    return row?.distance != null ? Number(row.distance) / 1000 : null;
  }

  // Fórmula Haversine — distancia entre dos puntos en km
  private haversineDistance(
    lat1: number,
    lng1: number,
    lat2: number,
    lng2: number,
  ): number {
    const R = 6371;
    const dLat = ((lat2 - lat1) * Math.PI) / 180;
    const dLng = ((lng2 - lng1) * Math.PI) / 180;
    const a =
      Math.sin(dLat / 2) ** 2 +
      Math.cos((lat1 * Math.PI) / 180) *
        Math.cos((lat2 * Math.PI) / 180) *
        Math.sin(dLng / 2) ** 2;
    return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
  }
}