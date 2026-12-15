import { HttpException, HttpStatus, Injectable, Logger } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { RedisService } from '../../common/services/redis.service';
import { Suggestion } from './entities/suggestion.entity';
import { CreateSuggestionDto } from './dto/create-suggestion.dto';

export const SUGGESTION_COOLDOWN_SECONDS = 86400;
const SUGGESTION_PREFIX = 'Servicio sugerido: ';

@Injectable()
export class SuggestionService {
  private readonly logger = new Logger(SuggestionService.name);

  constructor(
    @InjectRepository(Suggestion)
    private suggestionRepository: Repository<Suggestion>,
    private redisService: RedisService,
  ) {}

  async create(userId: string, dto: CreateSuggestionDto) {
    const description = dto.description.trim();
    const acquired = await this.redisService.acquireSuggestionCooldown(
      userId,
      SUGGESTION_COOLDOWN_SECONDS,
    );

    if (!acquired) {
      let remainingSeconds =
        await this.redisService.getSuggestionCooldownRemaining(userId);

      if (remainingSeconds <= 0) {
        const retried = await this.redisService.acquireSuggestionCooldown(
          userId,
          SUGGESTION_COOLDOWN_SECONDS,
        );
        if (retried) {
          return this.persistSuggestion(userId, description);
        }
        remainingSeconds =
          await this.redisService.getSuggestionCooldownRemaining(userId);
      }

      throw new HttpException(
        {
          message: 'Ya enviaste una sugerencia. Intenta nuevamente más tarde',
          remainingSeconds:
            remainingSeconds > 0
              ? remainingSeconds
              : SUGGESTION_COOLDOWN_SECONDS,
        },
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    return this.persistSuggestion(userId, description);
  }

  async getCooldownStatus(userId: string) {
    const remainingSeconds =
      await this.redisService.getSuggestionCooldownRemaining(userId);

    return {
      canSend: remainingSeconds <= 0,
      remainingSeconds,
      totalSeconds: SUGGESTION_COOLDOWN_SECONDS,
    };
  }

  async findMySuggestions(userId: string) {
    return this.suggestionRepository.find({
      where: { userId },
      order: { date: 'DESC' },
    });
  }

  private async persistSuggestion(userId: string, description: string) {
    try {
      let remainingSeconds =
        await this.redisService.getSuggestionCooldownRemaining(userId);
      if (remainingSeconds <= 0) {
        remainingSeconds = SUGGESTION_COOLDOWN_SECONDS;
      }

      const suggestion = this.suggestionRepository.create({
        userId,
        description: `${SUGGESTION_PREFIX}${description}`,
        status: 'pending',
      });

      const saved = await this.suggestionRepository.save(suggestion);

      return {
        suggestion: saved,
        remainingSeconds,
        totalSeconds: SUGGESTION_COOLDOWN_SECONDS,
      };
    } catch (error) {
      try {
        await this.redisService.releaseSuggestionCooldown(userId);
      } catch {
        this.logger.warn(`No se pudo liberar el cooldown de ${userId}`);
      }
      throw error;
    }
  }
}
