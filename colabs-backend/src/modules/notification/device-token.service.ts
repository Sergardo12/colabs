import { Injectable } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { In, Repository } from 'typeorm';
import { DeviceToken } from './entities/device-token.entity';
import { RegisterDeviceTokenDto } from './dto/device-token.dto';

const MAX_TOKENS_PER_USER = 10;

@Injectable()
export class DeviceTokenService {
  constructor(
    @InjectRepository(DeviceToken)
    private deviceTokenRepository: Repository<DeviceToken>,
  ) {}

  // El token es del dispositivo: si ya existía, pasa al usuario que inicia sesión ahora.
  async register(userId: string, dto: RegisterDeviceTokenDto) {
    await this.deviceTokenRepository.upsert(
      {
        userId,
        token: dto.token,
        platform: dto.platform,
        updatedAt: new Date(),
      },
      ['token'],
    );

    // Tope por usuario: se conservan los más recientes
    await this.deviceTokenRepository.query(
      `DELETE FROM device_tokens
       WHERE user_id = $1
         AND id NOT IN (
           SELECT id FROM device_tokens
           WHERE user_id = $1
           ORDER BY updated_at DESC
           LIMIT $2
         )`,
      [userId, MAX_TOKENS_PER_USER],
    );

    return { message: 'Token registrado' };
  }

  // Solo borra el token si pertenece al usuario autenticado. Es idempotente.
  async unregister(userId: string, token: string) {
    await this.deviceTokenRepository.delete({ userId, token });
    return { message: 'Token eliminado' };
  }

  async findTokensByUserId(userId: string): Promise<string[]> {
    const rows = await this.deviceTokenRepository.find({
      where: { userId },
      select: { token: true },
    });
    return rows.map((row) => row.token);
  }

  // Limpieza de tokens que FCM marcó como muertos
  async removeTokens(tokens: string[]) {
    if (tokens.length === 0) return;
    await this.deviceTokenRepository.delete({ token: In(tokens) });
  }
}