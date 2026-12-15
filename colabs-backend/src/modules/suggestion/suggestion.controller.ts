import { Controller, Get, Post, Body, UseGuards } from '@nestjs/common';
import {
  ApiTags,
  ApiOperation,
  ApiBearerAuth,
  ApiResponse,
} from '@nestjs/swagger';
import { SuggestionService } from './suggestion.service';
import { CreateSuggestionDto } from './dto/create-suggestion.dto';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from 'src/common/decorators/current-user.decorator';
import type { JwtPayload } from 'src/common/interfaces/jwt-payload.interface';

@ApiTags('suggestions')
@ApiBearerAuth()
@UseGuards(JwtAuthGuard)
@Controller('suggestions')
export class SuggestionController {
  constructor(private suggestionService: SuggestionService) {}

  @Post()
  @ApiOperation({ summary: 'Enviar sugerencia a Colabs' })
  @ApiResponse({
    status: 201,
    description: 'Sugerencia guardada y cooldown activado',
    schema: {
      example: {
        suggestion: {
          id: 'uuid',
          userId: 'uuid',
          description: 'Servicio sugerido: ...',
          status: 'pending',
          date: '2026-12-13T12:34:56.789Z',
        },
        remainingSeconds: 86400,
        totalSeconds: 86400,
      },
    },
  })
  @ApiResponse({
    status: 429,
    description: 'Ya existe un cooldown activo para este usuario',
    schema: {
      example: {
        statusCode: 429,
        message: 'Ya enviaste una sugerencia. Intenta nuevamente más tarde',
        remainingSeconds: 81234,
        path: '/api/suggestions',
        timestamp: '2026-12-13T12:34:56.789Z',
      },
    },
  })
  create(@CurrentUser() user: JwtPayload, @Body() dto: CreateSuggestionDto) {
    return this.suggestionService.create(user.id, dto);
  }

  @Get('cooldown')
  @ApiOperation({ summary: 'Estado del cooldown para enviar sugerencias' })
  @ApiResponse({
    status: 200,
    description: 'Estado actual del cooldown',
    schema: {
      example: {
        canSend: false,
        remainingSeconds: 81234,
        totalSeconds: 86400,
      },
    },
  })
  getCooldown(@CurrentUser() user: JwtPayload) {
    return this.suggestionService.getCooldownStatus(user.id);
  }

  @Get('my-suggestions')
  @ApiOperation({ summary: 'Mis sugerencias enviadas' })
  findMySuggestions(@CurrentUser() user: JwtPayload) {
    return this.suggestionService.findMySuggestions(user.id);
  }
}
