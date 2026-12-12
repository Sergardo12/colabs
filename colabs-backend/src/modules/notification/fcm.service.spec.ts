import { FcmService } from './fcm.service';

const mockSendEach = jest.fn();

jest.mock('firebase-admin/app', () => ({
  cert: jest.fn((path: string) => ({ path })),
  getApps: jest.fn(() => []),
  initializeApp: jest.fn(() => ({})),
}));
jest.mock('firebase-admin/messaging', () => ({
  getMessaging: jest.fn(() => ({ sendEachForMulticast: mockSendEach })),
}));

const buildService = (credentialsPath?: string) =>
  new FcmService({
    get: jest.fn(() => credentialsPath),
  } as unknown as ConfigService);

const failure = (code: string, message = '') => ({
  success: false,
  error: { code, message },
});

describe('FcmService', () => {
  beforeEach(() => {
    mockSendEach.mockReset();
  });

  it('sin ruta de credenciales queda desactivado y no envía nada', async () => {
    const service = buildService(undefined);

    expect(service.enabled).toBe(false);
    await expect(
      service.send(['tok-1'], { title: 't', body: 'b', data: {} }),
    ).resolves.toEqual([]);
    expect(mockSendEach).not.toHaveBeenCalled();
  });

  it('envía con prioridad alta y el payload recibido', async () => {
    mockSendEach.mockResolvedValue({ responses: [{ success: true }] });
    const service = buildService('/secrets/x.json');

    await service.send(['tok-1'], {
      title: 'Titulo',
      body: 'Cuerpo',
      data: { type: 'service_request_new' },
    });

    expect(service.enabled).toBe(true);
    expect(mockSendEach).toHaveBeenCalledWith(
      expect.objectContaining({
        tokens: ['tok-1'],
        notification: { title: 'Titulo', body: 'Cuerpo' },
        data: { type: 'service_request_new' },
        android: { priority: 'high' },
      }),
    );
  });

  it('devuelve solo los tokens muertos para que se borren', async () => {
    mockSendEach.mockResolvedValue({
      responses: [
        { success: true },
        failure('messaging/registration-token-not-registered'),
        failure('messaging/invalid-registration-token'),
        failure(
          'messaging/invalid-argument',
          'The registration token is not a valid FCM registration token',
        ),
        failure('messaging/internal-error'),
      ],
    });
    const service = buildService('/secrets/x.json');

    const dead = await service.send(['ok', 'a', 'b', 'c', 'd'], {
      title: 't',
      body: 'b',
      data: {},
    });

    // 'd' falló por un error temporal de FCM: no se borra
    expect(dead).toEqual(['a', 'b', 'c']);
  });
});