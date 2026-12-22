import { BadRequestException } from '@nestjs/common';
import { ConversationService } from './conversation.service';
import { MessageType } from './dto/send-message.dto';
import { ServiceRequestStatus } from '../../common/enums/service-request-status.enum';

describe('ConversationService scheduledAt', () => {
  it('copies scheduledAt when accepting an offer (Flow B)', async () => {
    const futureDate = new Date(Date.now() + 24 * 60 * 60 * 1000);
    const conversation = {
      id: 'c-1',
      userId: 'owner',
      status: 'offer_sent',
      profileColab: { occupations: [{ id: 'occ-1' }] },
    };
    const lastOffer = {
      id: 'm-1',
      amount: 100,
      scheduledAt: futureDate,
      type: MessageType.OFFER,
    };
    const serviceRequestRepository = {
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve({ id: 'sr-1', ...e })),
      findOne: jest.fn(),
    };
    const conversationRepository = {
      findOne: jest.fn(() => Promise.resolve(conversation)),
      save: jest.fn((e: any) => Promise.resolve(e)),
    };
    const messageRepository = {
      findOne: jest.fn(() => Promise.resolve(lastOffer)),
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve(e)),
    };

    const service = new ConversationService(
      conversationRepository as any,
      messageRepository as any,
      null as any,
      serviceRequestRepository as any,
      null as any,
      null as any,
      null as any,
      null as any,
    );

    const result = await service.acceptOffer('c-1', 'owner', {} as any);

    expect(serviceRequestRepository.create).toHaveBeenCalledWith(
      expect.objectContaining({
        status: ServiceRequestStatus.ACCEPTED,
        scheduledAt: futureDate,
        reminderSentAt: null,
      }),
    );
    expect(result.serviceRequest.scheduledAt).toEqual(futureDate);
  });

  it('rejects acceptance when scheduledAt is in the past (Flow B)', async () => {
    const conversation = {
      id: 'c-1',
      userId: 'owner',
      status: 'offer_sent',
      profileColab: { occupations: [{ id: 'occ-1' }] },
    };
    const lastOffer = {
      id: 'm-1',
      amount: 100,
      scheduledAt: new Date(Date.now() - 60_000),
      type: MessageType.OFFER,
    };
    const serviceRequestRepository = {
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve({ id: 'sr-1', ...e })),
    };
    const conversationRepository = {
      findOne: jest.fn(() => Promise.resolve(conversation)),
      save: jest.fn((e: any) => Promise.resolve(e)),
    };
    const messageRepository = {
      findOne: jest.fn(() => Promise.resolve(lastOffer)),
      create: jest.fn((e: any) => e),
      save: jest.fn((e: any) => Promise.resolve(e)),
    };

    const service = new ConversationService(
      conversationRepository as any,
      messageRepository as any,
      null as any,
      serviceRequestRepository as any,
      null as any,
      null as any,
      null as any,
      null as any,
    );

    await expect(service.acceptOffer('c-1', 'owner', {} as any)).rejects.toBeInstanceOf(
      BadRequestException,
    );
    expect(serviceRequestRepository.save).not.toHaveBeenCalled();
  });
});
