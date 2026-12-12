import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getMessaging, Messaging } from 'firebase-admin/messaging';

export interface PushPayload {
  title: string;
  body: string;
  data: Record<string, string>;
}

@Injectable()
export class FcmService {
  private readonly logger = new Logger(FcmService.name);
  private messaging: Messaging | null = null;

  constructor(configService: ConfigService) {
    const credentialsPath = configService.get<string>(
      'firebase.credentialsPath',
    );

    if (!credentialsPath) {
      this.logger.warn('FIREBASE_CREDENTIALS_PATH no definido: push desactivado');
      return;
    }

    try {
      const app =
        getApps()[0] ??
        initializeApp({ credential: cert(credentialsPath) });
      this.messaging = getMessaging(app);
    } catch {
      // No se registra el detalle del error: podría incluir contenido del archivo de credenciales
      this.logger.error(
        'No se pudo iniciar Firebase: revisa FIREBASE_CREDENTIALS_PATH. Push desactivado',
      );
    }
  }

  get enabled(): boolean {
    return this.messaging !== null;
  }

  // Envía el push a todos los tokens y devuelve los que FCM marcó como muertos, para borrarlos.
  async send(tokens: string[], payload: PushPayload): Promise<string[]> {
    if (!this.messaging || tokens.length === 0) return [];

    const response = await this.messaging.sendEachForMulticast({
      tokens,
      notification: { title: payload.title, body: payload.body },
      data: payload.data,
      android: { priority: 'high' },
      apns: { headers: { 'apns-priority': '10' } },
    });

    const deadTokens: string[] = [];
    response.responses.forEach((result, index) => {
      if (result.success) return;

      const code = result.error?.code;
      const message = result.error?.message ?? '';
      const isDeadToken =
        code === 'messaging/registration-token-not-registered' ||
        code === 'messaging/invalid-registration-token' ||
        (code === 'messaging/invalid-argument' &&
          /registration token/i.test(message));

      if (isDeadToken) deadTokens.push(tokens[index]);
      else this.logger.warn(`FCM falló (${code})`);
    });

    return deadTokens;
  }
}