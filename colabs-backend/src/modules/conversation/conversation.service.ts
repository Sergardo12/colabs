import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  ConflictException,
  BadRequestException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository, In } from 'typeorm';
import { Conversation } from './entities/conversation.entity';
import { Message } from '../message/entities/message.entity';
import { ProfileColab } from '../profile-colab/entities/profile-colab.entity';
import { ServiceRequest } from '../service-request/entities/service-request.entity';
import { Occupation } from '../occupation/entities/occupation.entity';
import { CreateConversationDto } from './dto/create-conversation.dto';
import { SendMessageDto, MessageType } from './dto/send-message.dto';
import { AcceptOfferDto } from './dto/accept-offer.dto';
import { ServiceRequestStatus } from '../../common/enums/service-request-status.enum';
import { CollabsGateway } from '../gateway/colabs.gateway';
import { ProposalService } from '../proposal/proposal.service';
import { toConversationView } from './mappers/conversation-public.mapper';
import { Post } from '../post/entities/post.entity';

@Injectable()
export class ConversationService {
  constructor(
    @InjectRepository(Conversation)
    private conversationRepository: Repository<Conversation>,

    @InjectRepository(Message)
    private messageRepository: Repository<Message>,

    @InjectRepository(ProfileColab)
    private profileColabRepository: Repository<ProfileColab>,

    @InjectRepository(ServiceRequest)
    private serviceRequestRepository: Repository<ServiceRequest>,

    @InjectRepository(Occupation)
    private occupationRepository: Repository<Occupation>,

    private collabsGateway: CollabsGateway,
    private proposalService: ProposalService,

    @InjectRepository(Post)
    private postRepository: Repository<Post>,
  ) {}

  async create(userId: string, dto: CreateConversationDto) {
    // Verificar que el colaborador existe
    const profileColab = await this.profileColabRepository.findOne({
      where: { id: dto.profileColabId },
      relations: ['occupations', 'user'],
    });

    if (
      !profileColab ||
      profileColab.status !== 'active' ||
      profileColab.user.status !== 'active'
    ) {
      throw new NotFoundException('Colaborador no encontrado');
    }
    // Verificar que el usuario no está intentando iniciar una conversación consigo mismo
    if (profileColab.userId === userId) {
      throw new BadRequestException(
        'No puedes iniciar una conversación contigo mismo',
      );
    }

    if (dto.postId) {
      const post = await this.postRepository.findOne({
        where: { id: dto.postId },
      });
      if (!post || post.profileColabId !== dto.profileColabId) {
        throw new BadRequestException(
          'El post no pertenece a este colaborador',
        );
      }
    }

    // Verificar que no existe ya una conversación activa en este mismo canal
    // (por post si viene postId; legacy sin postId solo por colaborador)
    const existing = await this.conversationRepository.findOne({
      where: {
        userId,
        profileColabId: dto.profileColabId,
        status: In(['open', 'offer_sent']),
        ...(dto.postId ? { postId: dto.postId } : {}),
      },
    });

    if (existing) {
      // Canal del mismo post ya abierto → devolverlo (ensure)
      if (dto.postId) return this.findOne(existing.id, userId);
      throw new ConflictException(
        'Ya tienes una conversación activa con este colaborador',
      );
    }

    const conversation = this.conversationRepository.create({
      userId,
      profileColabId: dto.profileColabId,
      postId: dto.postId,
      status: 'open',
    });
    await this.conversationRepository.save(conversation);

    // Devolver con relaciones (profileColab es obligatorio en el modelo del frontend)
    return this.findOne(conversation.id, userId);
  }

  async findMyConversations(userId: string) {
    const conversations = await this.conversationRepository
      .createQueryBuilder('conversation')
      .leftJoinAndSelect('conversation.profileColab', 'profileColab')
      .leftJoinAndSelect('profileColab.user', 'colabUser')
      .leftJoinAndSelect('profileColab.occupations', 'occupations')
      .leftJoinAndSelect('conversation.post', 'post')
      .leftJoinAndSelect('conversation.user', 'user')
      .leftJoin('conversation.messages', 'lastMessage')
      .addSelect('MAX(lastMessage.created_at)', 'last_message_at')
      .where('conversation.user_id = :userId', { userId })
      .orWhere('profileColab.user_id = :userId', { userId })
      .groupBy('conversation.id')
      .addGroupBy('profileColab.id')
      .addGroupBy('colabUser.id')
      .addGroupBy('occupations.id')
      .addGroupBy('post.id')
      .addGroupBy('user.id')
      .orderBy('last_message_at', 'DESC', 'NULLS LAST')
      .addOrderBy('conversation.created_at', 'DESC')
      .getRawAndEntities();

    const { entities, raw } = conversations;

    // raw trae una fila por (conversación, ocupación): se empareja por id, no por posición
    const lastMessageAtById = new Map<string, string | null>();
    for (const row of raw) {
      if (!lastMessageAtById.has(row.conversation_id)) {
        lastMessageAtById.set(row.conversation_id, row.last_message_at);
      }
    }

    return Promise.all(
      entities.map(async (conversation) => {
        const unreadCount = await this.messageRepository.count({
          where: {
            conversationId: conversation.id,
            isRead: false,
            senderId:
              conversation.userId === userId
                ? conversation.profileColab.userId
                : conversation.userId,
          },
        });

        return {
          ...toConversationView(conversation),
          lastMessageAt:
            lastMessageAtById.get(conversation.id) ?? conversation.createdAt,
          unreadCount,
        };
      }),
    );
  }

  // Carga la entidad verificando que el usuario participa (uso interno)
  private async loadAsParticipant(id: string, userId: string) {
    const conversation = await this.conversationRepository.findOne({
      where: { id },
      relations: [
        'profileColab',
        'profileColab.user',
        'profileColab.occupations',
        'user',
      ],
    });

    if (!conversation)
      throw new NotFoundException('Conversación no encontrada');

    const isParticipant =
      conversation.userId === userId ||
      conversation.profileColab.userId === userId;

    if (!isParticipant) {
      throw new ForbiddenException('No tienes acceso a esta conversación');
    }

    return conversation;
  }
  // Respuesta pública de una conversación.
  async findOne(id: string, userId: string) {
    const conversation = await this.loadAsParticipant(id, userId);
    return toConversationView(conversation);
  }

  async sendMessage(
    conversationId: string,
    userId: string,
    dto: SendMessageDto,
  ) {
    const conversation = await this.loadAsParticipant(conversationId, userId);

    if (conversation.status === 'closed' || conversation.status === 'expired') {
      throw new ForbiddenException('Esta conversación está cerrada');
    }

    // Si es una oferta — solo el colaborador puede enviarla
    if (dto.type === MessageType.OFFER) {
      if (conversation.status === 'accepted') {
        throw new ForbiddenException(
          'Ya se aceptó una oferta en esta conversación',
        );
      }
      // Flow A: las cotizaciones de una solicitud de servicio se envían con el
      // endpoint dedicado (POST /conversations/:id/quote). Esto protege el
      // estado de la conversación frente al flujo de ofertas (Flow B).

      if (conversation.serviceRequestId && !conversation.postId) {
        throw new ForbiddenException(
          'Usa la opción "Enviar cotización" para solicitudes de servicio',
        );
      }

      if (conversation.profileColab.userId !== userId) {
        throw new ForbiddenException(
          'Solo el colaborador puede enviar ofertas',
        );
      }

      if (!dto.amount) {
        throw new ForbiddenException('La oferta debe incluir un monto');
      }

      // Actualiza el status de la conversación
      conversation.status = 'offer_sent';
      await this.conversationRepository.save(conversation);
    }

    const scheduledAt =
      dto.type === MessageType.OFFER && dto.scheduledAt
        ? new Date(dto.scheduledAt)
        : undefined;

    const message = this.messageRepository.create({
      conversationId,
      senderId: userId,
      content: dto.content,
      type: dto.type ?? MessageType.TEXT,
      amount: dto.amount,
      scheduledAt,
      isRead: false,
    });

    const saved = await this.messageRepository.save(message);
    this.collabsGateway.emitNewMessage(conversationId, saved);
    return saved;
  }

  async findMessages(conversationId: string, userId: string) {
    await this.loadAsParticipant(conversationId, userId);

    // Marca mensajes como leídos
    await this.messageRepository
      .createQueryBuilder()
      .update(Message)
      .set({ isRead: true })
      .where('conversationId = :conversationId', { conversationId })
      .andWhere('senderId != :userId', { userId })
      .execute();

    return this.messageRepository.find({
      where: { conversationId },
      order: { createdAt: 'ASC' },
    });
  }

  async acceptOffer(
    conversationId: string,
    userId: string,
    dto: AcceptOfferDto,
  ) {
    const conversation = await this.conversationRepository.findOne({
      where: { id: conversationId },
      relations: ['profileColab', 'profileColab.occupations'],
    });

    if (!conversation)
      throw new NotFoundException('Conversación no encontrada');

    // Solo el demandante puede aceptar
    if (conversation.userId !== userId) {
      throw new ForbiddenException(
        'Solo el demandante puede aceptar la oferta',
      );
    }

    if (conversation.status !== 'offer_sent') {
      throw new ForbiddenException(
        'No hay una oferta pendiente en esta conversación',
      );
    }

    // Obtener el monto de la última oferta
    const lastOffer = await this.messageRepository.findOne({
      where: {
        conversationId,
        type: MessageType.OFFER,
      },
      order: { createdAt: 'DESC' },
    });

    if (!lastOffer) throw new NotFoundException('No se encontró la oferta');

    const scheduledAt = lastOffer.scheduledAt ?? null;
    if (scheduledAt && scheduledAt.getTime() <= Date.now()) {
      throw new BadRequestException(
        'La fecha propuesta ya pasó, pide una nueva cotización',
      );
    }

    // Obtener la primera ocupación del colaborador
    const occupationId = conversation.profileColab.occupations[0]?.id;

    if (!occupationId) {
      throw new ForbiddenException(
        'El colaborador no tiene ocupaciones registradas',
      );
    }

    // Crear el service_request automáticamente
    const serviceRequest = this.serviceRequestRepository.create({
      userId,
      occupationId,
      direction: dto.direction,
      description: `Servicio coordinado via chat — S/. ${lastOffer.amount}`,
      status: ServiceRequestStatus.ACCEPTED,
      acceptanceDate: new Date(),
      scheduledAt,
      reminderSentAt: null,
    });

    const saved = await this.serviceRequestRepository.save(serviceRequest);

    // Vincular la conversación con el service_request
    conversation.status = 'accepted';
    conversation.serviceRequestId = saved.id;
    await this.conversationRepository.save(conversation);

    // Mensaje del sistema
    const systemMessage = this.messageRepository.create({
      conversationId,
      senderId: userId,
      content: `Oferta aceptada. Se creó la solicitud de servicio por S/. ${lastOffer.amount}`,
      type: MessageType.TEXT,
      isRead: false,
    });
    await this.messageRepository.save(systemMessage);

    return {
      conversation,
      serviceRequest: saved,
    };
  }

  async sendQuote(
    conversationId: string,
    userId: string,
    amount: number,
    scheduledAt?: string,
  ) {
    const conversation = await this.loadAsParticipant(conversationId, userId);

    // Flow A: el chat está vinculado a una solicitud de servicio (no a un post)
    if (!conversation.serviceRequestId || conversation.postId) {
      throw new ForbiddenException(
        'Esta conversación no corresponde a una solicitud de servicio',
      );
    }

    // Solo el colaborador puede enviar cotizaciones
    if (conversation.profileColab.userId !== userId) {
      throw new ForbiddenException(
        'Solo el colaborador puede enviar cotizaciones',
      );
    }

    if (!amount || amount <= 0) {
      throw new ForbiddenException(
        'La cotización debe incluir un monto válido',
      );
    }

    // Si la cotización del chat ya fue aceptada por el demandante, la
    // conversación queda 'accepted' y no se permiten nuevas cotizaciones.
    if (conversation.status === 'accepted') {
      throw new ForbiddenException(
        'Ya ha sido aceptada una cotización, no se puede enviar otra',
      );
    }

    // Una sola cotización a la vez: si el colaborador ya tiene una
    // cotización sin respuesta (aceptar/rechazar), no puede enviar otra
    // hasta que el demandante decida.
    const hasPending = await this.proposalService.hasPendingProposal(
      conversation.profileColabId,
      conversation.serviceRequestId,
    );

    if (hasPending) {
      throw new ForbiddenException(
        'Ya tienes una cotización pendiente de respuesta. Espera la decisión del demandante.',
      );
    }

    const serviceRequest = await this.serviceRequestRepository.findOne({
      where: { id: conversation.serviceRequestId },
    });

    if (!serviceRequest) {
      throw new NotFoundException('Solicitud no encontrada');
    }

    if (
      serviceRequest.status !== ServiceRequestStatus.PENDING &&
      serviceRequest.status !== ServiceRequestStatus.ACCEPTED
    ) {
      throw new ForbiddenException('Esta solicitud ya no está disponible');
    }

    // Crea/reemplaza la cotización (propuesta) con el módulo existente.
    // Crea el canal automáticamente si aún no existe (no-op aquí) y
    // notifica al demandante vía proposal_received.
    await this.proposalService.createChatQuote(
      userId,
      conversation.serviceRequestId,
      amount,
      scheduledAt,
    );

    const message = this.messageRepository.create({
      conversationId,
      senderId: userId,
      content: `Cotización por S/. ${amount.toFixed(2)}`,
      type: MessageType.OFFER,
      amount,
      scheduledAt: scheduledAt ? new Date(scheduledAt) : undefined,
      isRead: false,
    });

    const saved = await this.messageRepository.save(message);
    this.collabsGateway.emitNewMessage(conversationId, saved);
    return saved;
  }

  async acceptQuote(conversationId: string, userId: string) {
    const conversation = await this.loadAsParticipant(conversationId, userId);

    if (!conversation.serviceRequestId || conversation.postId) {
      throw new ForbiddenException(
        'Esta conversación no corresponde a una solicitud de servicio',
      );
    }

    if (conversation.userId !== userId) {
      throw new ForbiddenException(
        'Solo el demandante puede aceptar la cotización',
      );
    }

    return this.proposalService.acceptQuote(conversationId, userId);
  }

  async rejectQuote(conversationId: string, userId: string) {
    const conversation = await this.loadAsParticipant(conversationId, userId);

    if (!conversation.serviceRequestId || conversation.postId) {
      throw new ForbiddenException(
        'Esta conversación no corresponde a una solicitud de servicio',
      );
    }

    if (conversation.userId !== userId) {
      throw new ForbiddenException(
        'Solo el demandante puede rechazar la cotización',
      );
    }

    return this.proposalService.rejectQuote(conversationId, userId);
  }

  async getQuoteStatus(conversationId: string, userId: string) {
    return this.proposalService.getQuoteStatus(conversationId, userId);
  }
}
