import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { RedisModule } from '../../common/redis.module';
import { SuggestionController } from './suggestion.controller';
import { SuggestionService } from './suggestion.service';
import { Suggestion } from './entities/suggestion.entity';

@Module({
  imports: [TypeOrmModule.forFeature([Suggestion]), RedisModule],
  controllers: [SuggestionController],
  providers: [SuggestionService],
  exports: [SuggestionService],
})
export class SuggestionModule {}
