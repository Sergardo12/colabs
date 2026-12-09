import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { CollabsGateway } from './colabs.gateway';
import { AuthModule } from '../auth/auth.module';
import { Conversation } from '../conversation/entities/conversation.entity';
import { User } from '../users/entities/user.entity';

@Module({
  imports: [
    AuthModule,
    TypeOrmModule.forFeature([Conversation, User]),
  ],
  providers: [CollabsGateway],
  exports: [CollabsGateway],
})
export class GatewayModule {}