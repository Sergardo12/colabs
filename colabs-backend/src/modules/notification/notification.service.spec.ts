/* eslint-disable @typescript-eslint/no-unsafe-assignment, @typescript-eslint/no-unsafe-member-access, @typescript-eslint/no-unsafe-call, @typescript-eslint/no-unsafe-return */
import { Logger } from '@nestjs/common';
import { Repository } from 'typeorm';
import { NotificationService } from './notification.service';
import { Notification } from './entities/notification.entity';
import { DeviceTokenService } from './device-token.service';
import { FcmService } from './fcm.service';

describe('NotificationService.findMyNotificationsEnriched', () => {
  it('la dirección exacta solo se devuelve al dueño o al colaborador ganador', async () => {
    const selects: string[][] = [];
    const qb: any = {
      leftJoin: jest.fn(() => qb),
      select: jest.fn((columns: string[]) => {
        selects.push(columns);
        return qb;
      }),
      where: jest.fn(() => qb),
      andWhere: jest.fn(() => qb),
      orderBy: jest.fn(() => qb),
      getRawMany: jest.fn(() => Promise.resolve([])),
    };
    const service = new NotificationService(
      {
        createQueryBuilder: jest.fn(() => qb),
      } as unknown as Repository<Notification>,
      null as unknown as DeviceTokenService,
      null as unknown as FcmService,
    );

    await service.findMyNotificationsEnriched('user-1');

    const direction = selects[0].find((c) => c.includes('"srDirection"'))!;
    expect(direction).toContain('sr.user_id = n.user_id');
    expect(direction).toContain("wp.status = 'accepted'");
    expect(direction).toContain('wc.post_id IS NOT NULL');
    expect(direction).toContain('ELSE NULL');
  });
});

describe('NotificationService.notify — push', () => {
  let repo: any;
  let deviceTokens: any;
  let fcm: any;
  let service: NotificationService;

  const dto = {
    userId: 'user-1',
    type: 'service_request_new',
    title: 'Nueva solicitud: Electricista',
    body: 'Fuga de agua',
    entityType: 'service_request',
    entityId: 'sr-1',
  };
  // notify lanza el push en segundo plano: hay que dejar que termine
  const flush = () => new Promise((resolve) => setImmediate(resolve));

  beforeEach(() => {
    jest.spyOn(Logger.prototype, 'warn').mockImplementation();
    repo = {
      create: jest.fn((entity: any) => entity),
      save: jest.fn((entity: any) => Promise.resolve({ id: 'n-1', ...entity })),
    };
    deviceTokens = {
      findTokensByUserId: jest.fn(() => Promise.resolve(['tok-1', 'tok-2'])),
      removeTokens: jest.fn(() => Promise.resolve()),
    };
    fcm = { enabled: true, send: jest.fn(() => Promise.resolve([])) };
    service = new NotificationService(repo, deviceTokens, fcm);
  });

  afterEach(() => jest.restoreAllMocks());

  it('envía el push a los tokens del usuario con un payload mínimo', async () => {
    await service.notify(dto);
    await flush();

    expect(deviceTokens.findTokensByUserId).toHaveBeenCalledWith('user-1');
    expect(fcm.send).toHaveBeenCalledWith(['tok-1', 'tok-2'], {
      title: dto.title,
      body: dto.body,
      data: {
        notificationId: 'n-1',
        type: 'service_request_new',
        entityType: 'service_request',
        entityId: 'sr-1',
      },
    });
  });

  it('con el push desactivado no consulta tokens', async () => {
    fcm.enabled = false;

    await service.notify(dto);
    await flush();

    expect(deviceTokens.findTokensByUserId).not.toHaveBeenCalled();
    expect(fcm.send).not.toHaveBeenCalled();
  });

  it('un usuario sin tokens no llama a FCM', async () => {
    deviceTokens.findTokensByUserId.mockResolvedValue([]);

    await service.notify(dto);
    await flush();

    expect(fcm.send).not.toHaveBeenCalled();
  });

  it('borra los tokens que FCM marcó como muertos', async () => {
    fcm.send.mockResolvedValue(['tok-2']);

    await service.notify(dto);
    await flush();

    expect(deviceTokens.removeTokens).toHaveBeenCalledWith(['tok-2']);
  });

  it('un fallo de FCM no rompe la notificación', async () => {
    fcm.send.mockRejectedValue(new Error('fcm caído'));

    await expect(service.notify(dto)).resolves.toMatchObject({ id: 'n-1' });
    await flush();
  });
});