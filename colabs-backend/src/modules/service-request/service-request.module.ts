import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ServiceRequestController } from './service-request.controller';
import { ServiceRequestService } from './service-request.service';
import { ServiceReminderService } from './service-reminder.service';
import { ServiceRequest } from './entities/service-request.entity';
import { ProfileColab } from '../profile-colab/entities/profile-colab.entity';
import { User } from '../users/entities/user.entity';
import { Occupation } from '../occupation/entities/occupation.entity';
import { Conversation } from '../conversation/entities/conversation.entity';
import { Message } from '../message/entities/message.entity';
import { Proposal } from '../proposal/entities/proposal.entity';
import { GatewayModule } from '../gateway/gateway.module';
import { RedisModule } from 'src/common/redis.module';
import { NotificationModule } from '../notification/notification.module';

@Module({
  imports: [
    TypeOrmModule.forFeature([
      ServiceRequest,
      ProfileColab,
      User,
      Occupation,
      Conversation,
      Message,
      Proposal,
    ]),
    GatewayModule,
    RedisModule,
    NotificationModule,
  ],
  controllers: [ServiceRequestController],
  providers: [ServiceRequestService, ServiceReminderService],
  exports: [ServiceRequestService],
})
export class ServiceRequestModule {}
