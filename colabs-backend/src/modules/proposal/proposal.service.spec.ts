import { ForbiddenException, NotFoundException } from '@nestjs/common';
import { ProposalService } from './proposal.service';
import { ServiceRequestStatus } from '../../common/enums/service-request-status.enum';

describe('ProposalService — quién puede cotizar', () => {
  let service: ProposalService;
  let profile: any;
  let request: any;
  let proposalRepository: any;

  beforeEach(() => {
    profile = {
      id: 'pc-1',
      userId: 'colab',
      user: {},
      occupations: [{ id: 'occ-1' }],
    };
    request = {
      id: 'sr-1',
      userId: 'owner',
      occupationId: 'occ-1',
      profileColabId: null,
      status: ServiceRequestStatus.PENDING,
    };
    proposalRepository = {
      findOne: jest.fn(() => Promise.resolve(null)),
      count: jest.fn(() => Promise.resolve(0)),
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve({ id: 'p-1', ...e })),
    };

    service = new ProposalService(
      proposalRepository,
      { findOne: jest.fn(() => Promise.resolve(request)) } as any,
      { findOne: jest.fn(() => Promise.resolve(profile)) } as any,
      null as any,
      null as any,
      null as any,
      null as any,
      null as any,
      null as any,
    );
  });

  it('rechaza cotizar la propia solicitud', async () => {
    request.userId = 'colab';

    await expect(
      service.create('colab', { serviceRequestId: 'sr-1', amount: 100 }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(proposalRepository.save).not.toHaveBeenCalled();
  });

  it('rechaza una solicitud directa dirigida a otro colaborador', async () => {
    request.profileColabId = 'pc-otro';

    await expect(
      service.create('colab', { serviceRequestId: 'sr-1', amount: 100 }),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(proposalRepository.save).not.toHaveBeenCalled();
  });

  it('rechaza una ocupación que el colaborador no ofrece', async () => {
    profile.occupations = [{ id: 'otra' }];

    await expect(
      service.create('colab', { serviceRequestId: 'sr-1', amount: 100 }),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(proposalRepository.save).not.toHaveBeenCalled();
  });

  it('con la solicitud aceptada, rechaza la cotización de un colaborador no elegido', async () => {
    request.status = ServiceRequestStatus.ACCEPTED;

    await expect(
      service.createChatQuote('colab', 'sr-1', 100),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(proposalRepository.save).not.toHaveBeenCalled();
  });
});