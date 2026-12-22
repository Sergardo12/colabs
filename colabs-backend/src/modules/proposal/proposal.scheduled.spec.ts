import { BadRequestException } from '@nestjs/common';
import { ProposalService } from './proposal.service';
import { ServiceRequestStatus } from '../../common/enums/service-request-status.enum';
import { ProposalStatus } from '../../common/enums/proposal-status.enum';

describe('ProposalService scheduledAt', () => {
  let service: ProposalService;
  let profile: any;
  let request: any;
  let proposalRepository: any;
  let serviceRequestRepository: any;

  const futureDate = new Date(Date.now() + 24 * 60 * 60 * 1000).toISOString();

  beforeEach(() => {
    profile = {
      id: 'pc-1',
      userId: 'colab',
      user: { id: 'colab', name: 'Ana', lastName: 'Lopez' },
      occupations: [{ id: 'occ-1' }],
    };
    request = {
      id: 'sr-1',
      userId: 'owner',
      occupationId: 'occ-1',
      profileColabId: null,
      status: ServiceRequestStatus.PENDING,
      occupation: { name: 'Plomeria' },
      location: null,
    };
    proposalRepository = {
      findOne: jest.fn(() => Promise.resolve(null)),
      count: jest.fn(() => Promise.resolve(0)),
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve({ id: 'p-1', ...e })),
      createQueryBuilder: jest.fn(() => ({
        update: jest.fn().mockReturnThis(),
        set: jest.fn().mockReturnThis(),
        where: jest.fn().mockReturnThis(),
        andWhere: jest.fn().mockReturnThis(),
        execute: jest.fn(() => Promise.resolve({ affected: 1 })),
      })),
    };
    serviceRequestRepository = {
      findOne: jest.fn(() => Promise.resolve(request)),
      update: jest.fn(() => Promise.resolve({ affected: 1 })),
      createQueryBuilder: jest.fn(() => ({
        select: jest.fn().mockReturnThis(),
        where: jest.fn().mockReturnThis(),
        setParameters: jest.fn().mockReturnThis(),
        getRawOne: jest.fn(() => Promise.resolve(null)),
      })),
    };

    service = new ProposalService(
      proposalRepository,
      serviceRequestRepository as any,
      { findOne: jest.fn(() => Promise.resolve(profile)) } as any,
      { findOne: jest.fn(() => Promise.resolve({ name: 'Ana', lastName: 'Lopez' })) } as any,
      { findOne: jest.fn(() => Promise.resolve(null)), create: jest.fn((e: any) => e), save: jest.fn(() => Promise.resolve({})) } as any,
      { create: jest.fn((e: any) => e), save: jest.fn((e: any) => Promise.resolve(e)) } as any,
      { notify: jest.fn(() => Promise.resolve({ id: 'n1', type: 'x', title: 't', body: 'b', entityType: 'proposal', entityId: 'p-1', creationDate: new Date() })) } as any,
      { getCollaboratorLocation: jest.fn(() => Promise.resolve(null)) } as any,
      { emitNewNotification: jest.fn(), emitNewMessage: jest.fn() } as any,
    );
  });

  it('copies scheduledAt to service request when accepting a proposal (Flow A card)', async () => {
    const proposal = {
      id: 'p-1',
      amount: 100,
      scheduledAt: new Date(futureDate),
      status: ProposalStatus.PENDING,
      serviceRequestId: 'sr-1',
      profileColabId: 'pc-1',
      serviceRequest: { ...request, status: ServiceRequestStatus.PENDING },
      profileColab: { userId: 'colab' },
    };
    proposalRepository.findOne.mockResolvedValue(proposal);

    await service.accept('p-1', 'owner');

    expect(serviceRequestRepository.update).toHaveBeenCalledWith(
      { id: 'sr-1' },
      expect.objectContaining({
        status: ServiceRequestStatus.ACCEPTED,
        scheduledAt: new Date(futureDate),
        reminderSentAt: null,
      }),
    );
  });

  it('rejects acceptance when scheduledAt is in the past', async () => {
    const proposal = {
      id: 'p-1',
      amount: 100,
      scheduledAt: new Date(Date.now() - 60_000),
      status: ProposalStatus.PENDING,
      serviceRequestId: 'sr-1',
      profileColabId: 'pc-1',
      serviceRequest: { ...request, status: ServiceRequestStatus.PENDING },
      profileColab: { userId: 'colab' },
    };
    proposalRepository.findOne.mockResolvedValue(proposal);

    await expect(service.accept('p-1', 'owner')).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(serviceRequestRepository.update).not.toHaveBeenCalled();
  });

  it('keeps existing scheduledAt untouched when accepted proposal has no scheduledAt', async () => {
    const proposal = {
      id: 'p-1',
      amount: 100,
      scheduledAt: null,
      status: ProposalStatus.PENDING,
      serviceRequestId: 'sr-1',
      profileColabId: 'pc-1',
      serviceRequest: { ...request, status: ServiceRequestStatus.PENDING },
      profileColab: { userId: 'colab' },
    };
    proposalRepository.findOne.mockResolvedValue(proposal);

    await service.accept('p-1', 'owner');

    const updateArg = serviceRequestRepository.update.mock.calls[0][1];
    expect(updateArg).toEqual(
      expect.objectContaining({ status: ServiceRequestStatus.ACCEPTED }),
    );
    expect(updateArg).not.toHaveProperty('scheduledAt');
    expect(updateArg).not.toHaveProperty('reminderSentAt');
  });

  it('copies scheduledAt when accepting a chat quote (Flow A chat)', async () => {
    const conversation = {
      id: 'c-1',
      userId: 'owner',
      serviceRequestId: 'sr-1',
      postId: null,
      status: 'open',
      profileColabId: 'pc-1',
      profileColab: { userId: 'colab' },
    };
    const proposal = {
      id: 'p-1',
      amount: 100,
      scheduledAt: new Date(futureDate),
      status: ProposalStatus.PENDING,
      serviceRequestId: 'sr-1',
      profileColabId: 'pc-1',
      serviceRequest: { ...request, status: ServiceRequestStatus.PENDING },
      profileColab: { userId: 'colab' },
    };

    const conversationRepo = {
      findOne: jest
        .fn()
        .mockResolvedValueOnce(conversation)
        .mockResolvedValueOnce(null),
      save: jest.fn((e: any) => Promise.resolve(e)),
    };
    const messageRepo = {
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve(e)),
    };
    const proposalRepo = {
      findOne: jest
        .fn()
        .mockResolvedValueOnce(proposal)
        .mockResolvedValueOnce({ ...proposal, status: ProposalStatus.ACCEPTED }),
      save: jest.fn((e: any) => Promise.resolve(e)),
      createQueryBuilder: jest.fn(() => ({
        update: jest.fn().mockReturnThis(),
        set: jest.fn().mockReturnThis(),
        where: jest.fn().mockReturnThis(),
        andWhere: jest.fn().mockReturnThis(),
        execute: jest.fn(() => Promise.resolve({ affected: 1 })),
      })),
    };

    const svc = new ProposalService(
      proposalRepo as any,
      serviceRequestRepository as any,
      { findOne: jest.fn(() => Promise.resolve(profile)) } as any,
      { findOne: jest.fn(() => Promise.resolve({ name: 'Ana', lastName: 'Lopez' })) } as any,
      conversationRepo as any,
      messageRepo as any,
      { notify: jest.fn(() => Promise.resolve({ id: 'n1', type: 'x', title: 't', body: 'b', entityType: 'proposal', entityId: 'p-1', creationDate: new Date() })) } as any,
      { getCollaboratorLocation: jest.fn(() => Promise.resolve(null)) } as any,
      { emitNewNotification: jest.fn(), emitNewMessage: jest.fn() } as any,
    );

    await svc.acceptQuote('c-1', 'owner');

    expect(serviceRequestRepository.update).toHaveBeenCalledWith(
      { id: 'sr-1' },
      expect.objectContaining({
        status: ServiceRequestStatus.ACCEPTED,
        scheduledAt: new Date(futureDate),
        reminderSentAt: null,
      }),
    );
  });
});
