import { ArgumentsHost, HttpException, HttpStatus } from '@nestjs/common';
import { GlobalExceptionFilter } from './http-exception.filter';

const createHost = (url: string) => {
  const json = jest.fn<void, [Record<string, unknown>]>();
  const status = jest.fn().mockReturnValue({ json });
  const response = { status, json };
  const request = { url };
  const host = {
    switchToHttp: () => ({
      getResponse: () => response,
      getRequest: () => request,
    }),
  } as unknown as ArgumentsHost;
  return { host, status, json };
};

describe('GlobalExceptionFilter', () => {
  const filter = new GlobalExceptionFilter();

  it('mantiene el cuerpo original cuando no hay remainingSeconds', () => {
    const { host, status, json } = createHost('/api/reports');

    filter.catch(new HttpException('Conflicto', HttpStatus.CONFLICT), host);

    expect(status).toHaveBeenCalledWith(HttpStatus.CONFLICT);
    const payload = json.mock.calls[0][0];
    expect(payload).toMatchObject({
      statusCode: HttpStatus.CONFLICT,
      message: 'Conflicto',
      path: '/api/reports',
    });
    expect(typeof payload.timestamp).toBe('string');
  });

  it('agrega remainingSeconds cuando viene en la excepción', () => {
    const { host, status, json } = createHost('/api/suggestions');

    filter.catch(
      new HttpException(
        {
          message: 'Ya enviaste una sugerencia. Intenta nuevamente más tarde',
          remainingSeconds: 1234,
        },
        HttpStatus.TOO_MANY_REQUESTS,
      ),
      host,
    );

    expect(status).toHaveBeenCalledWith(HttpStatus.TOO_MANY_REQUESTS);
    const payload = json.mock.calls[0][0];
    expect(payload).toMatchObject({
      statusCode: HttpStatus.TOO_MANY_REQUESTS,
      message: 'Ya enviaste una sugerencia. Intenta nuevamente más tarde',
      remainingSeconds: 1234,
      path: '/api/suggestions',
    });
    expect(typeof payload.timestamp).toBe('string');
  });
});
