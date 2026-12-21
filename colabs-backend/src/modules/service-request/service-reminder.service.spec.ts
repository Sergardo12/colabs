import { ServiceReminderService } from './service-reminder.service';

describe('ServiceReminderService', () => {
  const makeService = () => {
    const serviceRequestRepository = {
      query: jest.fn(),
      createQueryBuilder: jest.fn(),
    };
    const proposalRepository = {};
    const conversationRepository = {};
    const notificationService = {
      notify: jest.fn(() => Promise.resolve({ id: 'n1', type: 'service_reminder', title: 'Recordatorio de servicio', body: 'Recordatorio: tu servicio comienza en 1 hora', entityType: 'service_request', entityId: 'sr-1', creationDate: new Date() })),
    };
    const gateway = {
      emitNewNotification: jest.fn(),
    };

    const service = new ServiceReminderService(
      serviceRequestRepository as any,
      proposalRepository as any,
      conversationRepository as any,
      notificationService as any,
      gateway as any,
    );

    return { service, serviceRequestRepository, notificationService, gateway };
  };

  it('notifies demandante and colaborador and marks reminder_sent_at atomically', async () => {
    const { service, serviceRequestRepository, notificationService, gateway } = makeService();
    const candidate = {
      id: 'sr-1',
      userId: 'owner',
      scheduledAt: new Date('2026-12-20T22:30:00.000Z'),
      colabUserId: 'colab',
    };
    serviceRequestRepository.query.mockResolvedValue([candidate]);
    const qb = {
      update: jest.fn().mockReturnThis(),
      set: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      returning: jest.fn().mockReturnThis(),
      execute: jest.fn(() => Promise.resolve({ affected: 1 })),
    };
    serviceRequestRepository.createQueryBuilder.mockReturnValue(qb);

    await service.processDueReminders();

    expect(qb.set).toHaveBeenCalledWith({ reminderSentAt: expect.any(Date) });
    expect(notificationService.notify).toHaveBeenCalledTimes(2);
    expect(notificationService.notify).toHaveBeenCalledWith(
      expect.objectContaining({
        userId: 'owner',
        type: 'service_reminder',
        body: 'Recordatorio: tu servicio comienza en 1 hora',
        entityType: 'service_request',
        entityId: 'sr-1',
        data: { scheduledAt: '2026-12-20T22:30:00.000Z' },
      }),
    );
    expect(notificationService.notify).toHaveBeenCalledWith(
      expect.objectContaining({ userId: 'colab' }),
    );
    expect(gateway.emitNewNotification).toHaveBeenCalledTimes(2);
  });

  it('does not notify when atomic claim fails', async () => {
    const { service, serviceRequestRepository, notificationService } = makeService();
    serviceRequestRepository.query.mockResolvedValue([
      { id: 'sr-1', userId: 'owner', scheduledAt: new Date(), colabUserId: 'colab' },
    ]);
    const qb = {
      update: jest.fn().mockReturnThis(),
      set: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      returning: jest.fn().mockReturnThis(),
      execute: jest.fn(() => Promise.resolve({ affected: 0 })),
    };
    serviceRequestRepository.createQueryBuilder.mockReturnValue(qb);

    await service.processDueReminders();

    expect(notificationService.notify).not.toHaveBeenCalled();
  });

  it('continues with other candidates when one fails', async () => {
    const { service, serviceRequestRepository, notificationService } = makeService();
    serviceRequestRepository.query.mockResolvedValue([
      { id: 'sr-1', userId: 'owner1', scheduledAt: new Date('2026-12-20T22:30:00.000Z'), colabUserId: 'colab1' },
      { id: 'sr-2', userId: 'owner2', scheduledAt: new Date('2026-12-20T23:30:00.000Z'), colabUserId: 'colab2' },
    ]);
    const qb = {
      update: jest.fn().mockReturnThis(),
      set: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      returning: jest.fn().mockReturnThis(),
      execute: jest
        .fn()
        .mockRejectedValueOnce(new Error('boom'))
        .mockResolvedValueOnce({ affected: 1 }),
    };
    serviceRequestRepository.createQueryBuilder.mockReturnValue(qb);

    await service.processDueReminders();

    expect(notificationService.notify).toHaveBeenCalledWith(
      expect.objectContaining({ entityId: 'sr-2', userId: 'owner2' }),
    );
  });

  it('notifies only demandante when collaborator cannot be resolved', async () => {
    const { service, serviceRequestRepository, notificationService } = makeService();
    serviceRequestRepository.query.mockResolvedValue([
      { id: 'sr-1', userId: 'owner', scheduledAt: new Date('2026-12-20T22:30:00.000Z'), colabUserId: null },
    ]);
    const qb = {
      update: jest.fn().mockReturnThis(),
      set: jest.fn().mockReturnThis(),
      where: jest.fn().mockReturnThis(),
      andWhere: jest.fn().mockReturnThis(),
      returning: jest.fn().mockReturnThis(),
      execute: jest.fn(() => Promise.resolve({ affected: 1 })),
    };
    serviceRequestRepository.createQueryBuilder.mockReturnValue(qb);

    await service.processDueReminders();

    expect(notificationService.notify).toHaveBeenCalledTimes(1);
    expect(notificationService.notify).toHaveBeenCalledWith(
      expect.objectContaining({ userId: 'owner' }),
    );
  });
});
