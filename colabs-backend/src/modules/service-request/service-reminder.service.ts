import {
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { ServiceRequest } from './entities/service-request.entity';
import { Proposal } from '../proposal/entities/proposal.entity';
import { Conversation } from '../conversation/entities/conversation.entity';
import { NotificationService } from '../notification/notification.service';
import { CollabsGateway } from '../gateway/colabs.gateway';

type ReminderCandidate = {
  id: string;
  userId: string;
  scheduledAt: Date;
  colabUserId: string | null;
};

@Injectable()
export class ServiceReminderService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(ServiceReminderService.name);
  private interval: NodeJS.Timeout | null = null;
  private running = false;

  constructor(
    @InjectRepository(ServiceRequest)
    private readonly serviceRequestRepository: Repository<ServiceRequest>,
    @InjectRepository(Proposal)
    private readonly proposalRepository: Repository<Proposal>,
    @InjectRepository(Conversation)
    private readonly conversationRepository: Repository<Conversation>,
    private readonly notificationService: NotificationService,
    private readonly gateway: CollabsGateway,
  ) {}

  onModuleInit() {
    this.interval = setInterval(() => {
      void this.runSafely();
    }, 60_000);
  }

  onModuleDestroy() {
    if (this.interval) {
      clearInterval(this.interval);
      this.interval = null;
    }
  }

  async runSafely() {
    try {
      await this.processDueReminders();
    } catch (error) {
      this.logger.error(
        'Error processing service reminders',
        error instanceof Error ? error.stack : String(error),
      );
    }
  }

  async processDueReminders() {
    if (this.running) return;
    this.running = true;
    try {
      const candidates = await this.findCandidates();
      for (const candidate of candidates) {
        try {
          await this.processCandidate(candidate);
        } catch (error) {
          this.logger.error(
            `Error processing reminder for service request ${candidate.id}`,
            error instanceof Error ? error.stack : String(error),
          );
        }
      }
    } finally {
      this.running = false;
    }
  }

  async findCandidates(): Promise<ReminderCandidate[]> {
    const rows = await this.serviceRequestRepository.query(
      `
      SELECT
        sr.id,
        sr.user_id AS "userId",
        sr.scheduled_at AS "scheduledAt",
        COALESCE(winner_proposal_colab.user_id, winner_conversation_colab.user_id) AS "colabUserId"
      FROM service_requests sr
      LEFT JOIN LATERAL (
        SELECT pc.user_id
        FROM proposals p
        INNER JOIN profile_colab pc ON pc.id = p.profile_colab_id
        WHERE p.service_request_id = sr.id
          AND p.status = 'accepted'
        ORDER BY p.created_at DESC
        LIMIT 1
      ) winner_proposal_colab ON true
      LEFT JOIN LATERAL (
        SELECT pc.user_id
        FROM conversations c
        INNER JOIN profile_colab pc ON pc.id = c.profile_colab_id
        WHERE c.service_request_id = sr.id
          AND c.post_id IS NOT NULL
          AND c.status = 'accepted'
        ORDER BY c.created_at DESC
        LIMIT 1
      ) winner_conversation_colab ON true
      WHERE sr.status IN ('accepted', 'in_progress')
        AND sr.scheduled_at IS NOT NULL
        AND sr.reminder_sent_at IS NULL
        AND sr.scheduled_at > now()
        AND sr.scheduled_at <= now() + interval '1 hour'
        AND sr.scheduled_at - interval '1 hour' > COALESCE(sr.acceptance_date, sr.creation_date)
      `,
    );

    return rows.map((row: any) => ({
      id: row.id,
      userId: row.userId,
      scheduledAt: new Date(row.scheduledAt),
      colabUserId: row.colabUserId ?? null,
    }));
  }

  private async processCandidate(candidate: ReminderCandidate) {
    const claimed = await this.serviceRequestRepository
      .createQueryBuilder()
      .update(ServiceRequest)
      .set({ reminderSentAt: new Date() })
      .where('id = :id', { id: candidate.id })
      .andWhere('reminder_sent_at IS NULL')
      .andWhere('status IN (:...statuses)', {
        statuses: ['accepted', 'in_progress'],
      })
      .returning('id')
      .execute();

    if (!claimed.affected) return;

    const recipients = new Set<string>([candidate.userId]);
    if (candidate.colabUserId) {
      recipients.add(candidate.colabUserId);
    } else {
      this.logger.warn(
        `No collaborator resolved for service request ${candidate.id}; notifying only requester`,
      );
    }

    const scheduledAtIso = candidate.scheduledAt.toISOString();
    for (const userId of recipients) {
      try {
        const notification = await this.notificationService.notify({
          userId,
          type: 'service_reminder',
          title: 'Recordatorio de servicio',
          body: 'Recordatorio: tu servicio comienza en 1 hora',
          entityType: 'service_request',
          entityId: candidate.id,
          data: { scheduledAt: scheduledAtIso },
        });

        this.gateway.emitNewNotification(userId, {
          id: notification.id,
          userId: notification.userId,
          type: notification.type,
          title: notification.title,
          body: notification.body,
          entityType: notification.entityType,
          entityId: notification.entityId,
          isRead: false,
          creationDate: notification.creationDate,
        });
      } catch (error) {
        this.logger.error(
          `Error sending reminder notification for service request ${candidate.id} to user ${userId}`,
          error instanceof Error ? error.stack : String(error),
        );
      }
    }
  }
}
