import { Injectable, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import Redis from 'ioredis';

@Injectable()
export class RedisService implements OnModuleInit, OnModuleDestroy {
  private client!: Redis;
  private locationTtl = 7200; // 2 horas

  constructor(private configService: ConfigService) {}

  onModuleInit() {
    this.client = new Redis({
      host: this.configService.get<string>('redis.host'),
      port: this.configService.get<number>('redis.port'),
    });
    const configured = Number(this.configService.get('LOCATION_TTL_SECONDS'));
    if (Number.isFinite(configured) && configured > 0) {
      this.locationTtl = configured;
    }
  }

  onModuleDestroy() {
    this.client.disconnect();
  }

  // Guarda ubicación del colaborador con TTL
  async setCollaboratorLocation(
    userId: string,
    lat: number,
    lng: number,
    occupationIds: string[],
    ttl: number = this.locationTtl,
  ) {
    const key = `colab:${userId}`;
    const value = JSON.stringify({
      lat,
      lng,
      occupationIds,
    });
    await this.client.setex(key, ttl, value);
  }

  // Elimina la ubicación del colaborador
  async removeCollaboratorLocation(userId: string) {
    await this.client.del(`colab:${userId}`);
  }

  // Busca colaboradores cercanos por occupation
  async findNearbyCollaborators(occupationId: string): Promise<
    Array<{
      userId: string;
      lat: number;
      lng: number;
    }>
  > {
    const keys = await this.client.keys('colab:*');

    const collaborators: Array<{
      userId: string;
      lat: number;
      lng: number;
    }> = [];

    for (const key of keys) {
      const value = await this.client.get(key);
      if (!value) continue;

      const data = JSON.parse(value);
      if (data.occupationIds.includes(occupationId)) {
        const userId = key.replace('colab:', '');
        collaborators.push({ userId, lat: data.lat, lng: data.lng });
      }
    }

    return collaborators;
  }

  // Obtiene ubicación de un colaborador
  async getCollaboratorLocation(userId: string) {
    const value = await this.client.get(`colab:${userId}`);
    if (!value) return null;
    return JSON.parse(value);
  }

  private suggestionCooldownKey(userId: string) {
    return `service-suggestion:cooldown:${userId}`;
  }

  async acquireSuggestionCooldown(userId: string, ttlSeconds: number) {
    const result = await this.client.set(
      this.suggestionCooldownKey(userId),
      '1',
      'EX',
      ttlSeconds,
      'NX',
    );
    return result === 'OK';
  }

  async getSuggestionCooldownRemaining(userId: string): Promise<number> {
    const ttl = await this.client.ttl(this.suggestionCooldownKey(userId));
    return ttl > 0 ? ttl : 0;
  }

  async releaseSuggestionCooldown(userId: string) {
    await this.client.del(this.suggestionCooldownKey(userId));
  }
}
