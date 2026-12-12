import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import databaseConfig from './config/database.config';
import redisConfig from './config/redis.config';
import jwtConfig from './config/jwt.config';
import { AuthModule } from './modules/auth/auth.module';
import { OccupationModule } from './modules/occupation/occupation.module';
import { UsersModule } from './modules/users/users.module';
import { ProfileColabModule } from './modules/profile-colab/profile-colab.module';
import { GatewayModule } from './modules/gateway/gateway.module';
import { ServiceRequestModule } from './modules/service-request/service-request.module';
import { RedisModule } from './common/redis.module';
import { ProposalModule } from './modules/proposal/proposal.module';
import { PostModule } from './modules/post/post.module';
import { FavoriteModule } from './modules/favorite/favorite.module';
import { CommentRequestModule } from './modules/comment-request/comment-request.module';
import { ConversationModule } from './modules/conversation/conversation.module';
import { NotificationModule } from './modules/notification/notification.module';
import { ReportModule } from './modules/report/report.module';
import { SuggestionModule } from './modules/suggestion/suggestion.module';
import { SupportModule } from './modules/support/support.module';
import storageB2Config from './config/storage.config';
import { StorageModule } from './modules/storage/storage.module';
import { StatisticsModule } from './modules/statistics/statistics.module';
import firebaseConfig from './config/firebase.config';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      load: [databaseConfig, redisConfig, jwtConfig, storageB2Config, firebaseConfig],
      envFilePath: '.env',
    }),
    TypeOrmModule.forRootAsync({
      imports: [ConfigModule],
      useFactory: (configService: ConfigService) => ({
        type: 'postgres',
        host: configService.get<string>('database.host'),
        port: configService.get<number>('database.port'),
        username: configService.get<string>('database.username'),
        password: configService.get<string>('database.password'),
        database: configService.get<string>('database.database'),
        entities: [__dirname + '/modules/**/entities/*.entity{.ts,.js}'],
        migrations: [__dirname + '/database/migrations/*{.ts,.js}'],
        migrationsRun: process.env.NODE_ENV !== 'production',
        synchronize: process.env.NODE_ENV !== 'production',
        logging: process.env.NODE_ENV === 'development',
        timezone: 'Z',
      }),
      inject: [ConfigService],
    }),
    RedisModule,
    AuthModule,
    OccupationModule,
    UsersModule,
    ProfileColabModule,
    GatewayModule,
    ServiceRequestModule,
    ProposalModule,
    PostModule,
    FavoriteModule,
    CommentRequestModule,
    ConversationModule,
    NotificationModule,
    ReportModule,
    SuggestionModule,
    SupportModule,
    StorageModule,
    StatisticsModule,
  ],
})
export class AppModule {}
