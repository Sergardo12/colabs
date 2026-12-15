import { HttpException, HttpStatus } from '@nestjs/common';
import { Repository } from 'typeorm';
import { RedisService } from '../../common/services/redis.service';
import { CreateSuggestionDto } from './dto/create-suggestion.dto';
import { Suggestion } from './entities/suggestion.entity';
import {
  SUGGESTION_COOLDOWN_SECONDS,
  SuggestionService,
} from './suggestion.service';

interface SuggestionRepoMock {
  create: jest.Mock<Suggestion, [Partial<Suggestion>]>;
  save: jest.Mock<Promise<Suggestion>, [Suggestion]>;
  find: jest.Mock;
}

interface RedisMock {
  acquireSuggestionCooldown: jest.Mock<Promise<boolean>, [string, number]>;
  getSuggestionCooldownRemaining: jest.Mock<Promise<number>, [string]>;
  releaseSuggestionCooldown: jest.Mock<Promise<void>, [string]>;
}

const userId = 'user-1';
const dto: CreateSuggestionDto = {
  description: 'Fotografía para eventos',
};

describe('SuggestionService', () => {
  let repo: SuggestionRepoMock;
  let redis: RedisMock;
  let service: SuggestionService;

  beforeEach(() => {
    repo = {
      create: jest.fn<Suggestion, [Partial<Suggestion>]>(
        (data) => data as Suggestion,
      ),
      save: jest.fn<Promise<Suggestion>, [Suggestion]>((data) =>
        Promise.resolve({ ...data, id: 'suggestion-1' }),
      ),
      find: jest.fn().mockResolvedValue([]),
    };
    redis = {
      acquireSuggestionCooldown: jest
        .fn<Promise<boolean>, [string, number]>()
        .mockResolvedValue(true),
      getSuggestionCooldownRemaining: jest
        .fn<Promise<number>, [string]>()
        .mockResolvedValue(86000),
      releaseSuggestionCooldown: jest
        .fn<Promise<void>, [string]>()
        .mockResolvedValue(undefined),
    };
    service = new SuggestionService(
      repo as unknown as Repository<Suggestion>,
      redis as unknown as RedisService,
    );
  });

  it('adquiere el cooldown y guarda la sugerencia con el prefijo', async () => {
    const result = await service.create(userId, dto);

    expect(redis.acquireSuggestionCooldown).toHaveBeenCalledWith(
      userId,
      SUGGESTION_COOLDOWN_SECONDS,
    );
    expect(repo.create).toHaveBeenCalledWith({
      userId,
      description: 'Servicio sugerido: Fotografía para eventos',
      status: 'pending',
    });
    expect(result.remainingSeconds).toBe(86000);
    expect(result.totalSeconds).toBe(SUGGESTION_COOLDOWN_SECONDS);
    expect(redis.releaseSuggestionCooldown).not.toHaveBeenCalled();
  });

  it('responde 429 con el TTL cuando el cooldown ya existe', async () => {
    redis.acquireSuggestionCooldown.mockResolvedValue(false);
    redis.getSuggestionCooldownRemaining.mockResolvedValue(1234);
    expect.assertions(4);

    try {
      await service.create(userId, dto);
    } catch (error) {
      expect(error).toBeInstanceOf(HttpException);
      const exception = error as HttpException;
      expect(exception.getStatus()).toBe(HttpStatus.TOO_MANY_REQUESTS);
      const response = exception.getResponse() as {
        remainingSeconds: number;
      };
      expect(response.remainingSeconds).toBe(1234);
    }
    expect(repo.save).not.toHaveBeenCalled();
  });

  it('reintenta adquirir una vez si el TTL leído es 0', async () => {
    redis.acquireSuggestionCooldown
      .mockResolvedValueOnce(false)
      .mockResolvedValueOnce(true);
    redis.getSuggestionCooldownRemaining.mockResolvedValue(0);

    const result = await service.create(userId, dto);

    expect(redis.acquireSuggestionCooldown).toHaveBeenCalledTimes(2);
    expect(result.suggestion).toBeDefined();
    expect(repo.save).toHaveBeenCalledTimes(1);
  });

  it('libera la key y propaga el error si falla el insert', async () => {
    const error = new Error('insert failed');
    repo.save.mockRejectedValue(error);

    await expect(service.create(userId, dto)).rejects.toThrow(error);
    expect(redis.releaseSuggestionCooldown).toHaveBeenCalledWith(userId);
  });

  it('no inserta si Redis falla al adquirir', async () => {
    redis.acquireSuggestionCooldown.mockRejectedValue(new Error('redis down'));

    await expect(service.create(userId, dto)).rejects.toThrow('redis down');
    expect(repo.save).not.toHaveBeenCalled();
  });

  it('devuelve el estado del cooldown', async () => {
    redis.getSuggestionCooldownRemaining.mockResolvedValue(0);
    await expect(service.getCooldownStatus(userId)).resolves.toEqual({
      canSend: true,
      remainingSeconds: 0,
      totalSeconds: SUGGESTION_COOLDOWN_SECONDS,
    });

    redis.getSuggestionCooldownRemaining.mockResolvedValue(500);
    await expect(service.getCooldownStatus(userId)).resolves.toEqual({
      canSend: false,
      remainingSeconds: 500,
      totalSeconds: SUGGESTION_COOLDOWN_SECONDS,
    });
  });
});
