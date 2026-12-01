import { Repository } from 'typeorm';
import { ServiceRequestService } from './service-request.service';
import { ServiceRequest } from './entities/service-request.entity';
import { ProfileColab } from '../profile-colab/entities/profile-colab.entity';
import { User } from '../users/entities/user.entity';
import { Occupation } from '../occupation/entities/occupation.entity';
import { Conversation } from '../conversation/entities/conversation.entity';
import { Message } from '../message/entities/message.entity';
import { Proposal } from '../proposal/entities/proposal.entity';
import { NotificationService } from '../notification/notification.service';
import { RedisService } from '../../common/services/redis.service';
import { CollabsGateway } from '../gateway/colabs.gateway';

interface QbMock {
  leftJoinAndSelect: jest.Mock<QbMock, []>;
  where: jest.Mock<QbMock, []>;
  andWhere: jest.Mock<QbMock, [string, unknown?]>;
  orderBy: jest.Mock<QbMock, []>;
  getMany: jest.Mock<Promise<ServiceRequest[]>, []>;
}

interface ServiceRequestRepoMock {
  createQueryBuilder: jest.Mock<QbMock, [string]>;
}

describe('ServiceRequestService.findCancelledWithColab', () => {
  let qb: QbMock;
  let andWhereCalls: Array<{ condition: string; params?: unknown }>;
  let allServices: ServiceRequest[];
  let reportedIds: Set<string>;
  let serviceRequestRepository: ServiceRequestRepoMock;
  let service: ServiceRequestService;

  beforeEach(() => {
    andWhereCalls = [];
    allServices = [
      {
        id: 'sr-unreported',
        description: 'sin reporte',
        profileColabId: 'pc-1',
        occupationId: 'occ-1',
        occupation: { id: 'occ-1', name: 'Electricista', image: null },
        proposals: [],
      },
      {
        id: 'sr-reported',
        description: 'reportado',
        profileColabId: 'pc-2',
        occupationId: 'occ-1',
        occupation: { id: 'occ-1', name: 'Electricista', image: null },
        proposals: [],
      },
    ] as unknown as ServiceRequest[];
    reportedIds = new Set(['sr-reported']);

    qb = {} as QbMock;
    qb.leftJoinAndSelect = jest.fn<QbMock, []>(() => qb);
    qb.where = jest.fn<QbMock, []>(() => qb);
    qb.andWhere = jest.fn<QbMock, [string, unknown?]>((condition, params) => {
      andWhereCalls.push({ condition, params });
      return qb;
    });
    qb.orderBy = jest.fn<QbMock, []>(() => qb);
    qb.getMany = jest.fn<Promise<ServiceRequest[]>, []>(() => {
      const hasExclusion = andWhereCalls.some(
        ({ condition }) =>
          condition.includes('NOT EXISTS') &&
          condition.includes('FROM reports') &&
          condition.includes('r.service_request_id = sr.id'),
      );
      return Promise.resolve(
        hasExclusion
          ? allServices.filter((sr) => !reportedIds.has(sr.id))
          : allServices,
      );
    });

    serviceRequestRepository = {
      createQueryBuilder: jest.fn<QbMock, [string]>(() => qb),
    };

    service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      null as unknown as Repository<ProfileColab>,
      null as unknown as Repository<User>,
      null as unknown as Repository<Occupation>,
      null as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      null as unknown as Repository<Proposal>,
      null as unknown as NotificationService,
      null as unknown as RedisService,
      null as unknown as CollabsGateway,
    );
  });

  const hasNotExists = () =>
    andWhereCalls.some(
      ({ condition }) =>
        condition.includes('NOT EXISTS') &&
        condition.includes('FROM reports') &&
        condition.includes('r.service_request_id = sr.id'),
    );

  it('excluye los servicios que ya tienen reporte sin usar search', async () => {
    const result = await service.findCancelledWithColab('user-1');

    expect(hasNotExists()).toBe(true);
    expect(result.map((r) => r.id)).toEqual(['sr-unreported']);
  });

  it('excluye los servicios que ya tienen reporte usando search', async () => {
    const result = await service.findCancelledWithColab('user-1', 'electric');

    expect(hasNotExists()).toBe(true);
    expect(
      andWhereCalls.some(({ condition }) => condition.includes('ILIKE')),
    ).toBe(true);
    expect(result.map((r) => r.id)).toEqual(['sr-unreported']);
  });

  it('sigue devolviendo los servicios que no tienen reporte', async () => {
    const result = await service.findCancelledWithColab('user-1');

    expect(result).toEqual([
      expect.objectContaining({
        id: 'sr-unreported',
        profileColabId: 'pc-1',
      }),
    ]);
  });
});

describe('ServiceRequestService.create — Flujo A recipients', () => {
  const requesterId = 'user-requester';
  const occupationId = 'occ-1';
  const requestLat = -12.046;
  const requestLng = -77.042;

  const nearId = 'colab-near';
  const near2Id = 'colab-near-2';
  const farId = 'colab-far';
  const offlineId = 'colab-offline';

  const near = { userId: nearId, lat: -12.05, lng: -77.042 };
  const near2 = { userId: near2Id, lat: -12.048, lng: -77.042 };
  const far = { userId: farId, lat: -12.2, lng: -77.042 };
  const requester = { userId: requesterId, lat: requestLat, lng: requestLng };

  interface NearbyCollaborator {
    userId: string;
    lat: number;
    lng: number;
  }

  interface NotifyDto {
    userId: string;
    type: string;
    title: string;
    body: string;
    entityType?: string;
    entityId?: string;
  }

  let service: ServiceRequestService;
  let serviceRequestRepository: {
    create: jest.Mock<ServiceRequest, [Partial<ServiceRequest>]>;
    save: jest.Mock<Promise<ServiceRequest>, [ServiceRequest]>;
    createQueryBuilder: jest.Mock<any, []>;
    findOne: jest.Mock<Promise<ServiceRequest>, [any]>;
  };
  let profileColabRepository: { createQueryBuilder: jest.Mock };
  let occupationRepository: { findOne: jest.Mock };
  let notificationService: {
    notify: jest.Mock<Promise<{ id: string }>, [NotifyDto]>;
  };
  let redisService: {
    findNearbyCollaborators: jest.Mock<Promise<NearbyCollaborator[]>, [string]>;
    setCollaboratorStatus: jest.Mock<Promise<void>, [string, string]>;
  };
  let gateway: {
    emitNewServiceRequest: jest.Mock<void, [string[], Record<string, unknown>]>;
  };
  let saved: ServiceRequest;

  beforeEach(() => {
    saved = {
      id: 'sr-1',
      userId: requesterId,
      occupationId,
      direction: 'Av. Larco 420',
      description: 'Fuga de agua',
    } as ServiceRequest;

    const updateQb: any = {
      update: jest.fn().mockReturnThis(),
      set: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      execute: jest.fn().mockResolvedValue(undefined),
    };

    serviceRequestRepository = {
      create: jest.fn<ServiceRequest, [Partial<ServiceRequest>]>(
        (entity: Partial<ServiceRequest>) => entity as ServiceRequest,
      ),
      save: jest
        .fn<Promise<ServiceRequest>, [ServiceRequest]>()
        .mockResolvedValue(saved),
      createQueryBuilder: jest.fn<any, []>().mockReturnValue(updateQb),
      findOne: jest
        .fn<Promise<ServiceRequest>, [any]>()
        .mockResolvedValue(saved),
    };

    profileColabRepository = {
      createQueryBuilder: jest.fn(),
    };

    occupationRepository = {
      findOne: jest
        .fn()
        .mockResolvedValue({ id: occupationId, name: 'Electricista' }),
    };

    notificationService = {
      notify: jest
        .fn<Promise<{ id: string }>, [NotifyDto]>()
        .mockResolvedValue({ id: 'notification-1' }),
    };

    redisService = {
      findNearbyCollaborators: jest.fn<
        Promise<NearbyCollaborator[]>,
        [string]
      >(),
      setCollaboratorStatus: jest
        .fn<Promise<void>, [string, string]>()
        .mockResolvedValue(undefined),
    };

    gateway = {
      emitNewServiceRequest: jest.fn<
        void,
        [string[], Record<string, unknown>]
      >(),
    };

    service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      profileColabRepository as unknown as Repository<ProfileColab>,
      null as unknown as Repository<User>,
      occupationRepository as unknown as Repository<Occupation>,
      null as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      null as unknown as Repository<Proposal>,
      notificationService as unknown as NotificationService,
      redisService as unknown as RedisService,
      gateway as unknown as CollabsGateway,
    );
  });

  const createRequest = () =>
    service.create(requesterId, {
      lat: requestLat,
      lng: requestLng,
      direction: 'Av. Larco 420',
      occupationId,
      description: 'Fuga de agua',
    });

  const notifiedUserIds = () =>
    notificationService.notify.mock.calls.map(([dto]) => dto.userId);

  const emittedUserIds = () =>
    gateway.emitNewServiceRequest.mock.calls[0]?.[0] ?? [];

  const busyUserIds = () =>
    redisService.setCollaboratorStatus.mock.calls.map(([userId]) => userId);

  it('no notifica a un colaborador offline (sin clave en Redis)', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([near]);

    await createRequest();

    expect(redisService.findNearbyCollaborators).toHaveBeenCalledTimes(1);
    expect(redisService.findNearbyCollaborators).toHaveBeenCalledWith(
      occupationId,
    );
    expect(notifiedUserIds()).toEqual([nearId]);
    expect(notifiedUserIds()).not.toContain(offlineId);
    expect(emittedUserIds()).toEqual([nearId]);
    expect(busyUserIds()).toEqual([nearId]);
    expect(profileColabRepository.createQueryBuilder).not.toHaveBeenCalled();
  });

  it('notifica al colaborador online dentro de 5 km con la ocupación', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([near]);

    await createRequest();

    expect(notificationService.notify).toHaveBeenCalledTimes(1);
    expect(notificationService.notify).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: nearId,
        type: 'service_request_new',
        title: 'Nueva solicitud: Electricista',
        body: 'Fuga de agua',
        entityType: 'service_request',
        entityId: saved.id,
      }),
    );
    expect(gateway.emitNewServiceRequest).toHaveBeenCalledWith(
      [nearId],
      expect.objectContaining({ id: saved.id, occupationId }),
    );
    expect(redisService.setCollaboratorStatus).toHaveBeenCalledWith(
      nearId,
      'busy',
    );
    expect(
      redisService.findNearbyCollaborators.mock.invocationCallOrder[0],
    ).toBeLessThan(
      redisService.setCollaboratorStatus.mock.invocationCallOrder[0],
    );
  });

  it('no notifica al colaborador online a más de 5 km', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([near, far]);

    await createRequest();

    expect(notifiedUserIds()).toEqual([nearId]);
    expect(notifiedUserIds()).not.toContain(farId);
    expect(emittedUserIds()).toEqual([nearId]);
    expect(busyUserIds()).toEqual([nearId]);
  });

  it('nunca notifica ni emite al solicitante', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([requester, near]);

    await createRequest();

    expect(notifiedUserIds()).toEqual([nearId]);
    expect(emittedUserIds()).toEqual([nearId]);
    expect(busyUserIds()).toEqual([nearId]);
    expect(notifiedUserIds()).not.toContain(requesterId);
    expect(emittedUserIds()).not.toContain(requesterId);
    expect(busyUserIds()).not.toContain(requesterId);
  });

  it('sin destinatarios no emite, no marca busy, no notifica y no consulta la ocupación', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([]);

    await createRequest();

    expect(gateway.emitNewServiceRequest).not.toHaveBeenCalled();
    expect(redisService.setCollaboratorStatus).not.toHaveBeenCalled();
    expect(notificationService.notify).not.toHaveBeenCalled();
    expect(occupationRepository.findOne).not.toHaveBeenCalled();
    expect(profileColabRepository.createQueryBuilder).not.toHaveBeenCalled();
  });

  it('un fallo al notificar no rompe la creación ni impide notificar a los demás', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([near, near2]);
    notificationService.notify.mockImplementation((dto: NotifyDto) =>
      dto.userId === nearId
        ? Promise.reject(new Error('fallo de base de datos'))
        : Promise.resolve({ id: 'notification-ok' }),
    );

    await expect(createRequest()).resolves.toEqual(saved);

    expect(notificationService.notify).toHaveBeenCalledTimes(2);
    expect(notifiedUserIds()).toEqual([nearId, near2Id]);
    expect(emittedUserIds()).toEqual([nearId, near2Id]);
    expect(busyUserIds()).toEqual([nearId, near2Id]);
  });
});
