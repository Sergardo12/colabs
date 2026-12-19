import { ForbiddenException, NotFoundException, BadRequestException } from '@nestjs/common';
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
import { CancelledBy } from '../../common/enums/cancelled-by.enum';
import { ServiceRequestStatus } from '../../common/enums/service-request-status.enum';
import { ProposalStatus } from 'src/common/enums/proposal-status.enum';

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
        occupationId: 'occ-1',
        occupation: { id: 'occ-1', name: 'Electricista', image: null },
        proposals: [{ status: 'accepted', profileColabId: 'pc-1' }],
      },
      {
        id: 'sr-reported',
        description: 'reportado',
        occupationId: 'occ-1',
        occupation: { id: 'occ-1', name: 'Electricista', image: null },
        proposals: [{ status: 'accepted', profileColabId: 'pc-2' }],
      },
      {
        id: 'sr-directa-sin-aceptar',
        description: 'directa cancelada en pending',
        profileColabId: 'pc-3',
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

  it('no incluye una solicitud directa cancelada sin propuesta aceptada', async () => {
    const result = await service.findCancelledWithColab('user-1');

    expect(result.map((r) => r.id)).not.toContain('sr-directa-sin-aceptar');
  });
});

describe('ServiceRequestService.create â€” Flujo A recipients', () => {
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
    manager?: any;
  };
 let profileColabRepository: {
    createQueryBuilder: jest.Mock;
    findOne: jest.Mock;
  };
  let occupationRepository: { findOne: jest.Mock };
  let notificationService: {
    notify: jest.Mock<Promise<{ id: string }>, [NotifyDto]>;
  };
  let redisService: {
    findNearbyCollaborators: jest.Mock<Promise<NearbyCollaborator[]>, [string]>;
  };
  let gateway: {
    emitNewServiceRequest: jest.Mock<void, [string[], Record<string, unknown>]>;
  };
  let saved: ServiceRequest;
  let updateQb: any;

  beforeEach(() => {
    saved = {
      id: 'sr-1',
      userId: requesterId,
      occupationId,
      direction: 'Av. Larco 420',
      description: 'Fuga de agua',
    } as ServiceRequest;

    updateQb = {
      update: jest.fn().mockReturnThis(),
      set: jest.fn().mockReturnThis(),
      setParameters: jest.fn().mockReturnThis(),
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
    serviceRequestRepository.manager = {
      transaction: jest.fn((cb: (m: any) => Promise<unknown>) =>
        cb({ getRepository: () => serviceRequestRepository }),
      ),
    };

     profileColabRepository = {
      createQueryBuilder: jest.fn(),
      findOne: jest.fn(),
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
      >()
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
    expect(profileColabRepository.createQueryBuilder).not.toHaveBeenCalled();
  });

  it('notifica al colaborador online dentro de 5 km con la ocupaciÃ³n', async () => {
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
  });

  it('no notifica al colaborador online a mÃ¡s de 5 km', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([near, far]);

    await createRequest();

    expect(notifiedUserIds()).toEqual([nearId]);
    expect(notifiedUserIds()).not.toContain(farId);
    expect(emittedUserIds()).toEqual([nearId]);
  });

  it('nunca notifica ni emite al solicitante', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([requester, near]);

    await createRequest();

    expect(notifiedUserIds()).toEqual([nearId]);
    expect(emittedUserIds()).toEqual([nearId]);
    expect(notifiedUserIds()).not.toContain(requesterId);
    expect(emittedUserIds()).not.toContain(requesterId);
  });

  it('sin destinatarios no emite, no notifica y no consulta la ocupaciÃ³n', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([]);

    await createRequest();

    expect(gateway.emitNewServiceRequest).not.toHaveBeenCalled();
    expect(notificationService.notify).not.toHaveBeenCalled();
    expect(occupationRepository.findOne).not.toHaveBeenCalled();
    expect(profileColabRepository.createQueryBuilder).not.toHaveBeenCalled();
  });

  it('un fallo al notificar no rompe la creaciÃ³n ni impide notificar a los demÃ¡s', async () => {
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
  });

   it('guarda la ubicaciÃ³n con parÃ¡metros y una ubicaciÃ³n aproximada distinta', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([]);

    await createRequest();

    expect(updateQb.setParameters).toHaveBeenCalledWith(
      expect.objectContaining({ lng: requestLng, lat: requestLat }),
    );
    const params = updateQb.setParameters.mock.calls[0][0];
    expect(params.approxLat).not.toBe(requestLat);
    expect(params.approxLng).not.toBe(requestLng);

    const setArg = updateQb.set.mock.calls[0][0] as {
      location: () => string;
      approxLocation: () => string;
    };
    expect(setArg.location()).toBe('ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)');
    expect(setArg.approxLocation()).toBe(
      'ST_SetSRID(ST_MakePoint(:approxLng, :approxLat), 4326)',
    );
  });

  it('el payload del WebSocket no incluye la direcciÃ³n y usa coordenadas aproximadas', async () => {
    redisService.findNearbyCollaborators.mockResolvedValue([near]);

    await createRequest();

    const payload = gateway.emitNewServiceRequest.mock.calls[0][1];
    expect(payload).not.toHaveProperty('direction');
    expect(payload.lat).not.toBe(requestLat);
    expect(payload.lng).not.toBe(requestLng);
  });
  
   describe('Flujo C â€” solicitud directa', () => {
    const targetProfile = {
      id: 'pc-target',
      userId: 'user-target',
      status: 'active',
      user: { status: 'active' },
      occupations: [{ id: occupationId, name: 'Electricista' }],
    };

    const createDirect = () =>
      service.create(requesterId, {
        lat: requestLat,
        lng: requestLng,
        direction: 'Av. Larco 420',
        occupationId,
        description: 'Fuga de agua',
        profileColabId: 'pc-target',
      });

    it('emite y notifica al userId del colaborador, no a su profileColabId', async () => {
      profileColabRepository.findOne.mockResolvedValue(targetProfile);

      await createDirect();

      expect(gateway.emitNewServiceRequest).toHaveBeenCalledWith(
        ['user-target'],
        expect.objectContaining({ id: saved.id }),
      );
      expect(notifiedUserIds()).toEqual(['user-target']);
      expect(redisService.findNearbyCollaborators).not.toHaveBeenCalled();
    });

    it('rechaza un colaborador inactivo sin guardar nada', async () => {
      profileColabRepository.findOne.mockResolvedValue({
        ...targetProfile,
        status: 'inactive',
      });

      await expect(createDirect()).rejects.toBeInstanceOf(NotFoundException);
      expect(serviceRequestRepository.save).not.toHaveBeenCalled();
    });

    it('rechaza enviarse una solicitud a sÃ­ mismo', async () => {
      profileColabRepository.findOne.mockResolvedValue({
        ...targetProfile,
        userId: requesterId,
      });

      await expect(createDirect()).rejects.toBeInstanceOf(BadRequestException);
      expect(serviceRequestRepository.save).not.toHaveBeenCalled();
    });

    it('rechaza una ocupaciÃ³n que el colaborador no ofrece', async () => {
      profileColabRepository.findOne.mockResolvedValue({
        ...targetProfile,
        occupations: [{ id: 'otra-ocupacion', name: 'Pintura' }],
      });

      await expect(createDirect()).rejects.toBeInstanceOf(BadRequestException);
      expect(serviceRequestRepository.save).not.toHaveBeenCalled();
    });
});
    });
  


/* eslint-disable @typescript-eslint/no-unsafe-assignment, @typescript-eslint/no-unsafe-member-access, @typescript-eslint/no-unsafe-call, @typescript-eslint/no-unsafe-return, @typescript-eslint/no-unnecessary-type-assertion */
describe('ServiceRequestService.findHistory', () => {
  interface RawHistoryRow {
    id: string;
    status: string;
    user_id: string;
    direction: string | null;
    description: string | null;
    creation_date: Date | string;
    completion_date: Date | string | null;
    cancelled_at: Date | string | null;
    cancelled_by: string | null;
    occupation_id: string;
    occupation_name: string;
    occupation_image: string | null;
    accepted_amount: string | number | null;
  }

  let qb: any;
  let whereCalls: Array<{
    method: string;
    condition: string;
    params?: unknown;
  }>;
  let rawRows: RawHistoryRow[];
  let profile: { id: string } | null;
  let service: ServiceRequestService;

  const buildRow = (overrides: Partial<RawHistoryRow> = {}): RawHistoryRow => ({
    id: 'sr-1',
    status: ServiceRequestStatus.COMPLETED,
    user_id: 'viewer',
    direction: 'Av. Larco 420',
    description: 'Fuga de agua',
    creation_date: new Date('2026-01-01T00:00:00.000Z'),
    completion_date: new Date('2026-01-10T00:00:00.000Z'),
    cancelled_at: null,
    cancelled_by: null,
    occupation_id: 'occ-1',
    occupation_name: 'Electricidad',
    occupation_image: null,
    accepted_amount: '150.00',
    ...overrides,
  });

  const conditions = () => whereCalls.map((call) => call.condition).join(' ');

  beforeEach(() => {
    whereCalls = [];
    rawRows = [];
    profile = null;

    qb = {
      innerJoin: jest.fn(() => qb),
      select: jest.fn(() => qb),
      addSelect: jest.fn(() => qb),
      where: jest.fn((condition: string, params?: unknown) => {
        whereCalls.push({ method: 'where', condition, params });
        return qb;
      }),
      andWhere: jest.fn((condition: string, params?: unknown) => {
        whereCalls.push({ method: 'andWhere', condition, params });
        return qb;
      }),
      setParameter: jest.fn(() => qb),
      getRawMany: jest.fn(() => Promise.resolve(rawRows)),
    };

    const serviceRequestRepository = {
      createQueryBuilder: jest.fn(() => qb),
    };
    const profileColabRepository = {
      findOne: jest.fn(() => Promise.resolve(profile)),
    };

    service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      profileColabRepository as unknown as Repository<ProfileColab>,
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

  it('completado como demandante: rol, precio y fecha', async () => {
    rawRows = [buildRow()];

    const [item] = await service.findHistory('viewer');

    expect(item).toMatchObject({
      id: 'sr-1',
      status: ServiceRequestStatus.COMPLETED,
      viewerRole: 'demandante',
      cancelledBy: null,
      occupation: { id: 'occ-1', name: 'Electricidad', image: '' },
      direction: 'Av. Larco 420',
      description: 'Fuga de agua',
      historyDate: '2026-01-10T00:00:00.000Z',
    });
    expect(item.finalPrice).toBe(150);
    expect(typeof item.finalPrice).toBe('number');
  });

  it('completado como colaborador: ganador por propuesta aceptada', async () => {
    profile = { id: 'pc-1' };
    rawRows = [
      buildRow({
        id: 'sr-colab',
        user_id: 'otro-demandante',
        accepted_amount: '80.50',
      }),
    ];

    const [item] = await service.findHistory('colab-user');

    expect(item.viewerRole).toBe('colaborador');
    expect(item.finalPrice).toBe(80.5);
    expect(item.status).toBe(ServiceRequestStatus.COMPLETED);
    expect(item.cancelledBy).toBeNull();
  });

  it('cancelado por demandante: lo ven demandante y colaborador', async () => {
    const cancelledAt = new Date('2026-01-20T03:00:00.000Z');

    rawRows = [
      buildRow({
        id: 'sr-cancel',
        status: ServiceRequestStatus.CANCELLED,
        user_id: 'viewer',
        cancelled_by: CancelledBy.DEMANDANTE,
        cancelled_at: cancelledAt,
        completion_date: null,
        accepted_amount: '99.00',
      }),
    ];

    const [asDemandante] = await service.findHistory('viewer');
    expect(asDemandante.viewerRole).toBe('demandante');
    expect(asDemandante.cancelledBy).toBe(CancelledBy.DEMANDANTE);
    expect(asDemandante.finalPrice).toBe(0);
    expect(asDemandante.historyDate).toBe(cancelledAt.toISOString());

    profile = { id: 'pc-1' };
    rawRows = [
      buildRow({
        id: 'sr-cancel',
        status: ServiceRequestStatus.CANCELLED,
        user_id: 'otro-demandante',
        cancelled_by: CancelledBy.DEMANDANTE,
        cancelled_at: cancelledAt,
        completion_date: null,
        accepted_amount: '99.00',
      }),
    ];

    const [asColaborador] = await service.findHistory('colab-user');
    expect(asColaborador.viewerRole).toBe('colaborador');
    expect(asColaborador.cancelledBy).toBe(CancelledBy.DEMANDANTE);
    expect(asColaborador.finalPrice).toBe(0);
  });

  it('cancelado por colaborador: lo ven ambos con cancelledBy colaborador', async () => {
    const cancelledAt = new Date('2026-01-21T03:00:00.000Z');

    rawRows = [
      buildRow({
        id: 'sr-cancel-colab',
        status: ServiceRequestStatus.CANCELLED,
        user_id: 'viewer',
        cancelled_by: CancelledBy.COLABORADOR,
        cancelled_at: cancelledAt,
        completion_date: null,
      }),
    ];

    const [asDemandante] = await service.findHistory('viewer');
    expect(asDemandante.viewerRole).toBe('demandante');
    expect(asDemandante.cancelledBy).toBe(CancelledBy.COLABORADOR);

    profile = { id: 'pc-1' };
    rawRows = [
      buildRow({
        id: 'sr-cancel-colab',
        status: ServiceRequestStatus.CANCELLED,
        user_id: 'otro-demandante',
        cancelled_by: CancelledBy.COLABORADOR,
        cancelled_at: cancelledAt,
        completion_date: null,
      }),
    ];

    const [asColaborador] = await service.findHistory('colab-user');
    expect(asColaborador.viewerRole).toBe('colaborador');
    expect(asColaborador.cancelledBy).toBe(CancelledBy.COLABORADOR);
  });

  it('cancelado sin ganador: aparece solo para el demandante', async () => {
    const cancelledRow = buildRow({
      id: 'sr-sin-ganador',
      status: ServiceRequestStatus.CANCELLED,
      user_id: 'viewer',
      cancelled_by: null,
      cancelled_at: null,
      completion_date: null,
      creation_date: new Date('2026-01-02T00:00:00.000Z'),
    });

    rawRows = [cancelledRow];
    const [item] = await service.findHistory('viewer');

    expect(item.viewerRole).toBe('demandante');
    expect(item.cancelledBy).toBeNull();
    expect(item.historyDate).toBe('2026-01-02T00:00:00.000Z');
    expect(conditions()).not.toContain('winnerColabId');

    profile = { id: 'pc-1' };
    await service.findHistory('colab-user');
    expect(conditions()).toContain('wp.profile_colab_id = :winnerColabId');
    expect(conditions()).toContain('wc.profile_colab_id = :winnerColabId');
    // Una solicitud directa que el colaborador nunca aceptÃ³ no lo vuelve ganador
    expect(conditions()).not.toContain('sr.profile_colab_id');
  });

  it('excluye el Flujo B por conversaciÃ³n con post_id', async () => {
    rawRows = [];
    await service.findHistory('viewer');

    expect(conditions()).toContain('NOT EXISTS');
    expect(conditions()).toContain(
      'flowBConversation.service_request_id = sr.id',
    );
    expect(conditions()).toContain('flowBConversation.post_id IS NOT NULL');
  });

  it('ordena por historyDate descendente y desempata por id ascendente', async () => {
    rawRows = [
      buildRow({
        id: 'b',
        status: ServiceRequestStatus.COMPLETED,
        completion_date: new Date('2026-01-05T00:00:00.000Z'),
      }),
      buildRow({
        id: 'z',
        status: ServiceRequestStatus.CANCELLED,
        cancelled_at: new Date('2026-01-10T00:00:00.000Z'),
        completion_date: null,
      }),
      buildRow({
        id: 'a',
        status: ServiceRequestStatus.COMPLETED,
        completion_date: new Date('2026-01-10T00:00:00.000Z'),
      }),
    ];

    const result = await service.findHistory('viewer');

    expect(result.map((r) => r.id)).toEqual(['a', 'z', 'b']);
  });

  it('cancelado antiguo: fallback a creation_date cuando cancelled_at es null', async () => {
    rawRows = [
      buildRow({
        id: 'sr-antiguo',
        status: ServiceRequestStatus.CANCELLED,
        user_id: 'viewer',
        cancelled_at: null,
        cancelled_by: null,
        completion_date: null,
        creation_date: new Date('2026-01-03T09:30:00.000Z'),
      }),
    ];

    const [item] = await service.findHistory('viewer');

    expect(item.cancelledBy).toBeNull();
    expect(item.historyDate).toBe('2026-01-03T09:30:00.000Z');
    expect(item.finalPrice).toBe(0);
  });

  it('usuario sin profile_colab: solo consulta lo propio, sin rama colaborador', async () => {
    rawRows = [buildRow({ user_id: 'viewer' })];

    const result = await service.findHistory('viewer');

    expect(result).toHaveLength(1);
    expect(result[0].viewerRole).toBe('demandante');
    expect(conditions()).toContain('sr.user_id = :userId');
    expect(conditions()).not.toContain('profile_colab_id');
    expect(conditions()).not.toContain('winnerColabId');
  });
});

describe('ServiceRequestService.cancel â€” cancelled_by / cancelled_at', () => {
  let service: ServiceRequestService;
  let request: any;
  let winner: { id: string } | null;
  let savedEntity: any;
  let serviceRequestRepository: any;
  let profileColabRepository: any;
  let proposalRepository: any;
  let conversationRepository: any;
  let notificationService: any;
  let gateway: any;

  const winnerQuery = () => ({
    where: jest.fn().mockReturnThis(),
    andWhere: jest.fn().mockReturnThis(),
    getCount: jest.fn(() => Promise.resolve(winner ? 1 : 0)),
  });

  beforeEach(() => {
    request = {
      id: 'sr-1',
      userId: 'owner',
      status: ServiceRequestStatus.ACCEPTED,
    };
    winner = null;
    savedEntity = null;

    serviceRequestRepository = {
      findOne: jest.fn(() => Promise.resolve(request)),
      save: jest.fn((entity: any) => {
        savedEntity = entity;
        return Promise.resolve(entity);
      }),
      createQueryBuilder: jest.fn(() => winnerQuery()),
    };
    profileColabRepository = {
      findOne: jest.fn(() => Promise.resolve(null)),
    };
    proposalRepository = {
      update: jest.fn(() => Promise.resolve({})),
    };
    conversationRepository = {
      find: jest.fn(() => Promise.resolve([])),
      save: jest.fn(() => Promise.resolve({})),
    };
    notificationService = {
      notify: jest.fn(() => Promise.resolve({ id: 'n-1' })),
    };
    gateway = {
      emitNewMessage: jest.fn(),
      emitNewNotification: jest.fn(),
    };

    service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      profileColabRepository as unknown as Repository<ProfileColab>,
      null as unknown as Repository<User>,
      null as unknown as Repository<Occupation>,
      conversationRepository as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      proposalRepository as unknown as Repository<Proposal>,
      notificationService as unknown as NotificationService,
      null as unknown as RedisService,
      gateway as unknown as CollabsGateway,
    );
  });

  it('marca demandante cuando cancela el dueÃ±o', async () => {
    await service.cancel('sr-1', 'owner');

    expect(savedEntity.status).toBe(ServiceRequestStatus.CANCELLED);
    expect(savedEntity.cancelledBy).toBe(CancelledBy.DEMANDANTE);
    expect(savedEntity.cancelledAt).toBeInstanceOf(Date);
  });

  it('marca colaborador cuando cancela el colaborador ganador', async () => {
    winner = { id: 'sr-1' };
    profileColabRepository.findOne.mockResolvedValue({
      id: 'pc-1',
      userId: 'colab',
    });

    await service.cancel('sr-1', 'colab');

    expect(savedEntity.cancelledBy).toBe(CancelledBy.COLABORADOR);
    expect(savedEntity.cancelledAt).toBeInstanceOf(Date);
  });

  it('rechaza a un no-dueÃ±o que no es el colaborador ganador', async () => {
    winner = null;
    profileColabRepository.findOne.mockResolvedValue({
      id: 'pc-x',
      userId: 'intruso',
    });

    await expect(service.cancel('sr-1', 'intruso')).rejects.toBeInstanceOf(
      ForbiddenException,
    );
    expect(savedEntity).toBeNull();
  });
   it('consulta el ganador por propuesta aceptada o conversaciÃ³n de post aceptada', async () => {
    winner = { id: 'sr-1' };
    profileColabRepository.findOne.mockResolvedValue({
      id: 'pc-1',
      userId: 'colab',
    });
    const qb = winnerQuery();
    serviceRequestRepository.createQueryBuilder.mockReturnValue(qb);

    await service.cancel('sr-1', 'colab');

    const [condition, params] = qb.andWhere.mock.calls[0];
    expect(condition).toContain('FROM proposals wp');
    expect(condition).toContain('FROM conversations wc');
    expect(params).toEqual({
      winnerColabId: 'pc-1',
      winnerAccepted: ProposalStatus.ACCEPTED,
    });
  });
});

describe('ServiceRequestService.updateStatus', () => {
  let service: ServiceRequestService;
  let request: any;
  let serviceRequestRepository: any;

  beforeEach(() => {
    request = {
      id: 'sr-1',
      userId: 'owner',
      status: ServiceRequestStatus.PENDING,
    };

    serviceRequestRepository = {
      findOne: jest.fn(() => Promise.resolve(request)),
      save: jest.fn((entity: any) => Promise.resolve(entity)),
    };

    service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      null as unknown as Repository<ProfileColab>,
      null as unknown as Repository<User>,
      null as unknown as Repository<Occupation>,
      {
        find: jest.fn(() => Promise.resolve([])),
        save: jest.fn(),
      } as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      {
        update: jest.fn(() => Promise.resolve({})),
      } as unknown as Repository<Proposal>,
      {
        notify: jest.fn(() => Promise.resolve({ id: 'n-1' })),
      } as unknown as NotificationService,
      null as unknown as RedisService,
      {
        emitNewMessage: jest.fn(),
        emitNewNotification: jest.fn(),
      } as unknown as CollabsGateway,
    );
  });

  it('cancelar delega en cancel(): marca demandante y cancelledAt', async () => {
    const result: any = await service.updateStatus('sr-1', 'owner', {
      status: ServiceRequestStatus.CANCELLED,
    });

    expect(result.status).toBe(ServiceRequestStatus.CANCELLED);
    expect(result.cancelledBy).toBe(CancelledBy.DEMANDANTE);
    expect(result.cancelledAt).toBeInstanceOf(Date);
  });

  it.each([
    ServiceRequestStatus.PENDING,
    ServiceRequestStatus.ACCEPTED,
    ServiceRequestStatus.IN_PROGRESS,
    ServiceRequestStatus.COMPLETED,
  ])('rechaza cambiar manualmente a %s', async (status) => {
    await expect(
      service.updateStatus('sr-1', 'owner', { status }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(serviceRequestRepository.save).not.toHaveBeenCalled();
  });

  it('rechaza a un usuario que no es el dueÃ±o', async () => {
    await expect(
      service.updateStatus('sr-1', 'intruso', {
        status: ServiceRequestStatus.CANCELLED,
      }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(serviceRequestRepository.save).not.toHaveBeenCalled();
  });
});

describe('ServiceRequestService.findOne â€” autorizaciÃ³n', () => {
  let service: ServiceRequestService;
  let request: any;
  let profile: any;
  let winner: boolean;
  let location: { lat: number; lng: number } | null;
  let distanceKm: number | null;

  beforeEach(() => {
    request = {
      id: 'sr-1',
      userId: 'owner',
      occupationId: 'occ-1',
      direction: 'Av. Larco 420',
      location: 'POINT(-77.042 -12.046)',
      status: ServiceRequestStatus.PENDING,
      profileColabId: null,
      proposals: [],
    };
    profile = { id: 'pc-1', occupations: [{ id: 'occ-1' }] };
    winner = false;
    location = { lat: -12.046, lng: -77.042 };
    distanceKm = 2;

    const qb: any = {
      select: jest.fn(() => qb),
      addSelect: jest.fn(() => qb),
      where: jest.fn(() => qb),
      andWhere: jest.fn(() => qb),
      setParameters: jest.fn(() => qb),
      getCount: jest.fn(() => Promise.resolve(winner ? 1 : 0)),
      getRawOne: jest.fn(() =>
        Promise.resolve(
          distanceKm === null
            ? null
            : { distance: distanceKm * 1000, lng: -77.04, lat: -12.05 },
        ),
      ),
    };

    service = new ServiceRequestService(
      {
        findOne: jest.fn(() => Promise.resolve(request)),
        createQueryBuilder: jest.fn(() => qb),
      } as unknown as Repository<ServiceRequest>,
      {
        findOne: jest.fn(() => Promise.resolve(profile)),
      } as unknown as Repository<ProfileColab>,
      {
        findOne: jest.fn(() =>
          Promise.resolve({
            id: 'owner',
            name: 'Ana',
            lastName: 'PÃ©rez',
            imageProfile: null,
          }),
        ),
      } as unknown as Repository<User>,
      null as unknown as Repository<Occupation>,
      null as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      null as unknown as Repository<Proposal>,
      null as unknown as NotificationService,
      {
        getCollaboratorLocation: jest.fn(() => Promise.resolve(location)),
      } as unknown as RedisService,
      null as unknown as CollabsGateway,
    );
  });

  it('el dueÃ±o ve la solicitud con la direcciÃ³n exacta', async () => {
    const result: any = await service.findOne('sr-1', 'owner');

    expect(result.direction).toBe('Av. Larco 420');
    expect(result.location).toBe('POINT(-77.042 -12.046)');
  });

  it('un usuario sin perfil de colaborador recibe 404', async () => {
    profile = null;

    await expect(service.findOne('sr-1', 'extraÃ±o')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('un colaborador de otra ocupaciÃ³n recibe 404', async () => {
    profile.occupations = [{ id: 'otra' }];

    await expect(service.findOne('sr-1', 'colab')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('una solicitud abierta a mÃ¡s de 5 km recibe 404', async () => {
    distanceKm = 6;

    await expect(service.findOne('sr-1', 'colab')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('una solicitud abierta cercana de su ocupaciÃ³n se ve sin direcciÃ³n exacta', async () => {
    const result: any = await service.findOne('sr-1', 'colab');

    expect(result.direction).toBeNull();
    expect(result.location).toEqual({
      type: 'Point',
      coordinates: [-77.04, -12.05],
    });
    expect(result.distanceKm).toBe(2);
    expect(result.user.name).toBe('Ana');
  });

  it('una solicitud directa a otro colaborador recibe 404', async () => {
    request.profileColabId = 'pc-otro';

    await expect(service.findOne('sr-1', 'colab')).rejects.toBeInstanceOf(
      NotFoundException,
    );
  });

  it('el destinatario de una solicitud directa la ve sin direcciÃ³n, aunque estÃ© lejos', async () => {
    request.profileColabId = 'pc-1';
    distanceKm = 30;

    const result: any = await service.findOne('sr-1', 'colab');

    expect(result.direction).toBeNull();
    expect(result.location).toEqual({
      type: 'Point',
      coordinates: [-77.04, -12.05],
    });
  });

  it('el ganador ve la direcciÃ³n exacta', async () => {
    request.status = ServiceRequestStatus.ACCEPTED;
    winner = true;

    const result: any = await service.findOne('sr-1', 'colab');

    expect(result.direction).toBe('Av. Larco 420');
    expect(result.location).toBe('POINT(-77.042 -12.046)');
  });
});

describe('ServiceRequestService.findMyRequests', () => {
  type RatingQb = {
    where: jest.Mock;
    addSelect: jest.Mock;
    getRawMany: jest.Mock;
  };

  const makeRatingQb = (raw: any[]): RatingQb => {
    const qb: RatingQb = {
      where: jest.fn(),
      addSelect: jest.fn(),
      getRawMany: jest.fn().mockResolvedValue(raw),
    };
    qb.where.mockReturnValue(qb);
    qb.addSelect.mockReturnValue(qb);
    return qb;
  };

  it('agrega averageRating legacy por profileColabId Ãºnico y mantiene el contrato', async () => {
    const requests = [
      {
        id: 'sr-1',
        reopenedFromId: null,
        proposals: [
          {
            id: 'p-accepted',
            profileColabId: 'colab-a',
            status: ProposalStatus.ACCEPTED,
            profileColab: {
              id: 'colab-a',
              about: 'Electricista',
              trades: [],
              status: 'active',
              createdAt: new Date('2026-01-01'),
              user: {
                id: 'u-a',
                name: 'Bryan',
                lastName: 'Fernandez',
                profileImage: null,
              },
            },
          },
          {
            id: 'p-pending',
            profileColabId: 'colab-b',
            status: ProposalStatus.PENDING,
            profileColab: {
              id: 'colab-b',
              about: 'Gasfitero',
              trades: [],
              status: 'active',
              createdAt: new Date('2026-01-01'),
              user: {
                id: 'u-b',
                name: 'Otro',
                lastName: 'Colab',
                profileImage: null,
              },
            },
          },
          {
            id: 'p-no-profile',
            profileColabId: null,
            status: ProposalStatus.REJECTED,
            profileColab: null,
          },
        ],
      },
      {
        id: 'sr-2',
        reopenedFromId: 'sr-1',
        proposals: [
          {
            id: 'p-dup',
            profileColabId: 'colab-a',
            status: ProposalStatus.PENDING,
            profileColab: {
              id: 'colab-a',
              about: 'Electricista',
              trades: [],
              status: 'active',
              createdAt: new Date('2026-01-01'),
              user: {
                id: 'u-a',
                name: 'Bryan',
                lastName: 'Fernandez',
                profileImage: null,
              },
            },
          },
        ],
      },
    ] as unknown as ServiceRequest[];

    const serviceRequestRepository = {
      find: jest.fn().mockResolvedValue(requests),
    };
    const ratingQb = makeRatingQb([
      { profileColab_id: 'colab-a', avg_rating: '4.0000000000000000' },
      { profileColab_id: 'colab-b', avg_rating: null },
    ]);
    const profileColabRepository = {
      createQueryBuilder: jest.fn().mockReturnValue(ratingQb),
    };

    const service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      profileColabRepository as unknown as Repository<ProfileColab>,
      null as unknown as Repository<User>,
      null as unknown as Repository<Occupation>,
      null as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      null as unknown as Repository<Proposal>,
      null as unknown as NotificationService,
      null as unknown as RedisService,
      null as unknown as CollabsGateway,
    );

    const result = await service.findMyRequests('user-1');

    expect(profileColabRepository.createQueryBuilder).toHaveBeenCalledTimes(1);
    expect(profileColabRepository.createQueryBuilder).toHaveBeenCalledWith('profileColab');
    expect(ratingQb.where).toHaveBeenCalledWith('profileColab.id IN (:...profileColabIds)', {
      profileColabIds: ['colab-a', 'colab-b'],
    });
    expect(ratingQb.addSelect).toHaveBeenCalledTimes(1);

    expect(result[0].proposals[0].profileColab.averageRating).toBe(4);
    expect(result[0].proposals[1].profileColab.averageRating).toBe(0);
    expect(result[0].proposals[2].profileColab).toBeUndefined();
    expect(result[1].proposals[0].profileColab.averageRating).toBe(4);
    expect(result[0].proposalsCount).toBe(1);
    expect(result[0].hasBeenReopened).toBe(true);
    expect(result[1].hasBeenReopened).toBe(false);
  });

  it('no consulta ratings cuando no hay profileColabIds en propuestas', async () => {
    const requests = [
      {
        id: 'sr-empty',
        reopenedFromId: null,
        proposals: [{ id: 'p-1', profileColabId: null, status: ProposalStatus.PENDING, profileColab: null }],
      },
    ] as unknown as ServiceRequest[];

    const serviceRequestRepository = {
      find: jest.fn().mockResolvedValue(requests),
    };
    const profileColabRepository = {
      createQueryBuilder: jest.fn(),
    };

    const service = new ServiceRequestService(
      serviceRequestRepository as unknown as Repository<ServiceRequest>,
      profileColabRepository as unknown as Repository<ProfileColab>,
      null as unknown as Repository<User>,
      null as unknown as Repository<Occupation>,
      null as unknown as Repository<Conversation>,
      null as unknown as Repository<Message>,
      null as unknown as Repository<Proposal>,
      null as unknown as NotificationService,
      null as unknown as RedisService,
      null as unknown as CollabsGateway,
    );

    const result = await service.findMyRequests('user-1');

    expect(profileColabRepository.createQueryBuilder).not.toHaveBeenCalled();
    expect(result[0].proposalsCount).toBe(1);
    expect(result[0].proposals[0].profileColab).toBeUndefined();
  });
});

