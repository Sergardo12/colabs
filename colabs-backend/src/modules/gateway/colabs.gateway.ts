import {
  WebSocketGateway,
  WebSocketServer,
  SubscribeMessage,
  MessageBody,
  ConnectedSocket,
  OnGatewayInit,
  OnGatewayConnection,
  OnGatewayDisconnect,
  WsException,
} from '@nestjs/websockets';
import { UsePipes, ValidationPipe } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { Server, Socket } from 'socket.io';
import { Conversation } from '../conversation/entities/conversation.entity';
import { User } from '../users/entities/user.entity';
import { JoinConversationDto } from './dto/gateway-events.dto';

// setTimeout no admite más de ~24.8 días
const MAX_TIMER_MS = 2_147_483_647;

@WebSocketGateway({
  // App móvil nativa: no usa CORS. Si algún día hay Flutter Web, se abre solo ese origen.
  cors: { origin: false },
  namespace: '/colabs',
})
// whitelist: descarta campos extra que mande una versión vieja de Flutter
@UsePipes(
  new ValidationPipe({
    whitelist: true,
    exceptionFactory: (errors) => new WsException(errors),
  }),
)
export class CollabsGateway
  implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect
{
  @WebSocketServer()
  server!: Server;

  constructor(
    private readonly jwtService: JwtService,
    @InjectRepository(Conversation)
    private readonly conversationRepository: Repository<Conversation>,
    @InjectRepository(User)
    private readonly userRepository: Repository<User>,
  ) {}

  private userRoom(userId: string) {
    return `user_${userId}`;
  }

  private extractToken(client: Socket): string | null {
    const fromAuth = client.handshake.auth?.token;
    if (typeof fromAuth === 'string' && fromAuth) return fromAuth;

    const header = client.handshake.headers.authorization;
    if (typeof header === 'string' && header.startsWith('Bearer ')) {
      return header.slice(7);
    }
    return null;
  }

  // Middleware: se ejecuta ANTES de que el socket quede conectado.
  // Si falla, el cliente recibe connect_error y nunca llega a emitir eventos.
  afterInit(server: Server) {
    server.use(async (socket, next) => {
      try {
        const token = this.extractToken(socket);
        if (!token) return next(new Error('unauthorized'));

        const payload = await this.jwtService.verifyAsync<{
          sub: string;
          exp: number;
        }>(token);

        const user = await this.userRepository.findOne({
          where: { id: payload.sub },
          select: { id: true, status: true },
        });
        if (!user || user.status !== 'active') {
          return next(new Error('unauthorized'));
        }

        socket.data.userId = user.id;
        socket.data.exp = payload.exp;
        next();
      } catch {
        // mensaje genérico: no revelar si falló la firma, la expiración o el usuario
        next(new Error('unauthorized'));
      }
    });
  }

  handleConnection(client: Socket) {
    const userId = client.data.userId as string;
    client.join(this.userRoom(userId));

    // Un socket abierto no debe sobrevivir al JWT que lo autenticó
    const ms = (client.data.exp as number) * 1000 - Date.now();
    client.data.expiryTimer = setTimeout(
      () => client.disconnect(true),
      Math.min(Math.max(ms, 0), MAX_TIMER_MS),
    );
  }

  handleDisconnect(client: Socket) {
    // La disponibilidad del colaborador NO depende del socket: vive en Redis con TTL.
    clearTimeout(client.data.expiryTimer);
  }

  @SubscribeMessage('join_conversation')
  async handleJoinConversation(
    @MessageBody() data: JoinConversationDto,
    @ConnectedSocket() client: Socket,
  ) {
    const userId = client.data.userId as string;

    const isParticipant = await this.conversationRepository.count({
      where: [
        { id: data.conversationId, userId },
        { id: data.conversationId, profileColab: { userId } },
      ],
    });

    if (!isParticipant) {
      throw new WsException('No tienes acceso a esta conversación');
    }

    await client.join(`conversation_${data.conversationId}`);
  }

  @SubscribeMessage('leave_conversation')
  async handleLeaveConversation(
    @MessageBody() data: JoinConversationDto,
    @ConnectedSocket() client: Socket,
  ) {
    await client.leave(`conversation_${data.conversationId}`);
  }

  // Emitir nuevo mensaje a todos en la sala — llamado desde ConversationService
  emitNewMessage(conversationId: string, message: any) {
    this.server
      .to(`conversation_${conversationId}`)
      .emit('new_message', message);
  }

  // Se reemplazará por push cuando exista el módulo de notificaciones
  emitNewServiceRequest(collaboratorIds: string[], serviceRequest: any) {
    for (const userId of collaboratorIds) {
      this.server
        .to(this.userRoom(userId))
        .emit('new_service_request', serviceRequest);
    }
  }

  // Notificación a un usuario específico (ej: propuesta recibida)
  emitNewNotification(userId: string, notification: any) {
    this.server
      .to(this.userRoom(userId))
      .emit('proposal_received', notification);
  }
}