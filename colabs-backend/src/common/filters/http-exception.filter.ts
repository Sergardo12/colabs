import {
  ExceptionFilter,
  Catch,
  ArgumentsHost,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Request, Response } from 'express';

@Catch()
export class GlobalExceptionFilter implements ExceptionFilter {
  private readonly logger = new Logger(GlobalExceptionFilter.name);

  catch(exception: unknown, host: ArgumentsHost) {
    const ctx = host.switchToHttp();
    const response = ctx.getResponse<Response>();
    const request = ctx.getRequest<Request>();

    let status = HttpStatus.INTERNAL_SERVER_ERROR;
    let message = 'Error interno del servidor';
    let errors: string[] | null = null;
    let remainingSeconds: number | undefined;

    if (exception instanceof HttpException) {
      status = exception.getStatus();
      const exceptionResponse = exception.getResponse();

      if (typeof exceptionResponse === 'string') {
        message = exceptionResponse;
      } else if (typeof exceptionResponse === 'object') {
        const resp = exceptionResponse as Record<string, unknown>;
        const respMessage = resp.message;
        // class-validator devuelve array de errores
        if (typeof respMessage === 'string') {
          message = respMessage;
        } else if (Array.isArray(respMessage)) {
          errors = respMessage.filter(
            (item): item is string => typeof item === 'string',
          );
          message = 'Error de validación';
        }
        const respRemaining = resp.remainingSeconds;
        if (typeof respRemaining === 'number') {
          remainingSeconds = respRemaining;
        }
      }
    } else if (exception instanceof Error) {
      message = exception.message;
      this.logger.error(exception.message, exception.stack);
    }

    const errorResponse = {
      statusCode: status,
      message,
      ...(errors && { errors }),
      ...(remainingSeconds !== undefined && { remainingSeconds }),
      path: request.url,
      timestamp: new Date().toISOString(),
    };

    this.logger.warn(`${request.method} ${request.url} → ${status}`);

    response.status(status).json(errorResponse);
  }
}
