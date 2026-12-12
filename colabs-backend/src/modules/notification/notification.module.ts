import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { NotificationController } from './notification.controller';
import { NotificationService } from './notification.service';
import { Notification } from './entities/notification.entity';
import { DeviceToken } from './entities/device-token.entity';
import { DeviceTokenController } from './device-token.controller';
import { FcmService } from './fcm.service';
import { DeviceTokenService } from './device-token.service';

@Module({
  imports: [TypeOrmModule.forFeature([Notification, DeviceToken])],
  controllers: [NotificationController, DeviceTokenController],
  providers: [NotificationService, DeviceTokenService, FcmService],
  exports: [NotificationService],
})
export class NotificationModule {}