import { ObjectLiteral, SelectQueryBuilder } from 'typeorm';
import { CommentRequest } from '../../service-request/entities/comment-request.entity';
import { Proposal } from '../../proposal/entities/proposal.entity';

/**
 * Agrega el promedio de rating como columna `avg_rating`.
 * Misma lógica que existía en search y propuestas (sin cambios de criterio).
 */
export function addAvgRatingSelect<T extends ObjectLiteral>(
  qb: SelectQueryBuilder<T>,
  colabAlias: string,
): SelectQueryBuilder<T> {
  return qb.addSelect(
    (sub) =>
      sub
        .select('AVG(cr.rating)', 'avg_rating')
        .from(CommentRequest, 'cr')
        .innerJoin(
          Proposal,
          'p',
          'p.service_request_id = cr.service_request_id',
        )
        .where(`p.profile_colab_id = ${colabAlias}.id`)
        .andWhere('cr.status = :ratingStatus', { ratingStatus: 'active' }),
    'avg_rating',
  );
}

/** Empareja el rating por id del colaborador, no por posición de fila. */
export function ratingsByColabId(
  raw: Record<string, any>[],
  colabAlias: string,
): Map<string, number> {
  const ratings = new Map<string, number>();
  for (const row of raw) {
    const id = row[`${colabAlias}_id`];
    if (id && !ratings.has(id)) {
      ratings.set(id, Math.round(Number(row.avg_rating ?? 0) * 10) / 10);
    }
  }
  return ratings;
}