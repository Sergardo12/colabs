import { Repository } from 'typeorm';
import { DeviceTokenService } from './device-token.service';
import { DeviceToken } from './entities/device-token.entity';

describe('DeviceTokenService', () => {
  let repo: any;
  let service: DeviceTokenService;

  beforeEach(() => {
    repo = {
      upsert: jest.fn(() => Promise.resolve({})),
      query: jest.fn(() => Promise.resolve([])),
      delete: jest.fn(() => Promise.resolve({})),
      find: jest.fn(() =>
        Promise.resolve([{ token: 'tok-1' }, { token: 'tok-2' }]),
      ),
    };
    service = new DeviceTokenService(repo as Repository<DeviceToken>);
  });

  it('register: hace upsert por token, así el token pasa al usuario que inicia sesión', async () => {
    await service.register('user-1', { token: 'tok-1', platform: 'android' });

    expect(repo.upsert).toHaveBeenCalledWith(
      {
        userId: 'user-1',
        token: 'tok-1',
        platform: 'android',
        updatedAt: expect.any(Date),
      },
      ['token'],
    );
  });

  it('register: limita a 10 tokens por usuario', async () => {
    await service.register('user-1', { token: 'tok-1', platform: 'ios' });

    const [sql, params] = repo.query.mock.calls[0];
    expect(sql).toContain('DELETE FROM device_tokens');
    expect(params).toEqual(['user-1', 10]);
  });

  it('unregister: solo borra el token si es del usuario autenticado', async () => {
    await service.unregister('user-1', 'tok-1');

    expect(repo.delete).toHaveBeenCalledWith({
      userId: 'user-1',
      token: 'tok-1',
    });
  });

  it('findTokensByUserId: devuelve solo los strings de los tokens', async () => {
    await expect(service.findTokensByUserId('user-1')).resolves.toEqual([
      'tok-1',
      'tok-2',
    ]);
  });

  it('removeTokens: sin tokens no consulta la base de datos', async () => {
    await service.removeTokens([]);
    expect(repo.delete).not.toHaveBeenCalled();

    await service.removeTokens(['tok-1']);
    expect(repo.delete).toHaveBeenCalledWith({ token: expect.anything() });
  });
});