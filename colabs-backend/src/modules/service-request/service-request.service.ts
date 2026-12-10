import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  ConflictException,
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
    // Crear la solicitud con PostGIS
    const serviceRequest = this.serviceRequestRepository.create({
      userId,
      occupationId: dto.occupationId,
      direction: dto.direction,
      description: dto.description,
      profileColabId: dto.profileColabId,
      status: ServiceRequestStatus.PENDING,
    });

    const saved = await this.serviceRequestRepository.save(serviceRequest);

    // Actualiza la ubicación con PostGIS por separado
    await this.serviceRequestRepository
      .createQueryBuilder()
      .update(ServiceRequest)
      .set({
        location: () => 'ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)',
      })
      .setParameters({ lng: dto.lng, lat: dto.lat })
      .where('id = :id', { id: saved.id })
      .execute();

    // Flujo C — solicitud directa a un colaborador específico
    if (dto.profileColabId) {
      // Notificar solo a ese colaborador via WebSocket
      this.collabsGateway.emitNewServiceRequest([dto.profileColabId], {
        id: saved.id,
        occupationId: saved.occupationId,
        direction: saved.direction,
        description: saved.description,
        lat: dto.lat,
        lng: dto.lng,
      });

      // Notificación persistente solo a ese colaborador
      const occupation = await this.occupationRepository.findOne({
        where: { id: dto.occupationId },
      });
      const occupationName = occupation?.name ?? 'Servicio';

      // Obtener el userId del profileColab
      const profileColab = await this.profileColabRepository.findOne({
        where: { id: dto.profileColabId },
      });

      if (profileColab) {
        await this.notificationService.notify({
          userId: profileColab.userId,
          type: 'service_request_new',
          title: `Solicitud directa: ${occupationName}`,
          body: saved.description ?? saved.direction ?? '',
          entityType: 'service_request',
          entityId: saved.id,
        });
      }

      return this.serviceRequestRepository.findOne({
        where: { id: saved.id },
        relations: ['occupation'],
      });
    }

    // Flujo A — solicitud a colaboradores cercanos
    await this.notifyNearbyRequest(saved, dto.lat, dto.lng);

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
        direction: saved.direction,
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
        body: saved.description ?? saved.direction ?? '',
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
      .andWhere('sr.occupationId IN (:...occupationIds)', { occupationIds })
      .andWhere('sr.userId != :userId', { userId })
      .andWhere(
        `ST_DWithin(
          sr.location,
          ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography,
          5000
        )`,
        { lat: location.lat, lng: location.lng },
      )
      .andWhere(
        `NOT EXISTS (
          SELECT 1
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.profile_colab_id = :profileColabId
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

    const pending = requests.entities.map((r, i) =>
      toView(r, requests.raw[i].distance),
    );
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

    // Añade el número de propuestas/cotizaciones pendientes recibidas por solicitud
    return requests.map(({ proposals, ...request }) => ({
      ...request,
      proposals: proposals?.map((proposal) => ({
        ...proposal,
        profileColab: proposal.profileColab
          ? toColabPublicView(proposal.profileColab)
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
   * - Colaborador: solicitudes donde su profile_colab fue el ganador, por
   *   profile_colab_id o por la propuesta aceptada (accept() no persiste
   *   profile_colab_id). Los cancelados sin ganador no aparecen aquí.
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
      qb.andWhere(
        `(
          sr.user_id = :userId
          OR sr.profile_colab_id = :profileColabId
          OR EXISTS (
            SELECT 1
            FROM proposals winnerProposal
            WHERE winnerProposal.service_request_id = sr.id
              AND winnerProposal.status = :acceptedStatus
              AND winnerProposal.profile_colab_id = :profileColabId
          )
        )`,
        { userId, profileColabId: profile.id },
      );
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

  // Detalle de una solicitud con ocupación y propuestas. TODO(PR 2b): validar que userId sea el dueño o un colaborador participante.
  async findOne(id: string, userId: string) {
    const request = await this.serviceRequestRepository.findOne({
      where: { id },
      relations: ['occupation', 'proposals', 'proposals.profileColab'],
    });

    if (!request) throw new NotFoundException('Solicitud no encontrada');

    return request;
  }

  // Cambia el estado de una solicitud (solo el dueño). TODO(PR 2b): validar las transiciones permitidas entre estados.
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

    request.status = dto.status;

    if (dto.status === ServiceRequestStatus.COMPLETED) {
      request.completionDate = new Date();
    }

    if (dto.status === ServiceRequestStatus.ACCEPTED) {
      request.acceptanceDate = new Date();
    }

    if (dto.status === ServiceRequestStatus.CANCELLED) {
      // Solo el dueño llega aquí (guard de arriba).
      request.cancelledBy = CancelledBy.DEMANDANTE;
      request.cancelledAt = new Date();
    }

    return this.serviceRequestRepository.save(request);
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

    // Solo el colaborador cuya propuesta fue aceptada puede iniciar el trabajo
    const winner = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .where('sr.id = :id', { id })
      .andWhere(
        `EXISTS (
          SELECT 1
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.profile_colab_id = :profileColabId
            AND p.status = :acceptedStatus
        )`,
        {
          profileColabId: profile.id,
          acceptedStatus: ProposalStatus.ACCEPTED,
        },
      )
      .getOne();

    if (!winner) {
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

    // Solo el colaborador cuya propuesta fue aceptada puede finalizar
    const winner = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .where('sr.id = :id', { id })
      .andWhere(
        `EXISTS (
          SELECT 1
          FROM proposals p
          WHERE p.service_request_id = sr.id
            AND p.profile_colab_id = :profileColabId
            AND p.status = :acceptedStatus
        )`,
        {
          profileColabId: profile.id,
          acceptedStatus: ProposalStatus.ACCEPTED,
        },
      )
      .getOne();

    if (!winner) {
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
        const winner = await this.serviceRequestRepository
          .createQueryBuilder('sr')
          .where('sr.id = :id', { id })
          .andWhere(
            `EXISTS (
              SELECT 1
              FROM proposals p
              WHERE p.service_request_id = sr.id
                AND p.profile_colab_id = :profileColabId
                AND p.status = :acceptedStatus
            )`,
            {
              profileColabId: profile.id,
              acceptedStatus: ProposalStatus.ACCEPTED,
            },
          )
          .getOne();

        isWinner = !!winner;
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
   * ganador. Cubre:
   * - Flujo C/directo: profileColabId se guarda al crear la solicitud.
   * - Flujo A/B: el ganador está en la propuesta aceptada (el accept actual
   *   no persiste profile_colab_id en service_requests).
   * Se excluyen los cancelados en pending sin colaborador.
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
        `(
          sr.profile_colab_id IS NOT NULL
          OR EXISTS (
            SELECT 1
            FROM proposals p
            WHERE p.service_request_id = sr.id
              AND p.status = :acceptedStatus
          )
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
      const winnerProfileColabId =
        request.profileColabId ??
        request.proposals?.find(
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

    // Coordenadas del servicio original (pueden ser null en Flujo B)
    const coords = await this.serviceRequestRepository
      .createQueryBuilder('sr')
      .select('ST_X(sr.location::geometry)', 'lng')
      .addSelect('ST_Y(sr.location::geometry)', 'lat')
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