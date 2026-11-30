import { CommentRequest } from '../../service-request/entities/comment-request.entity';
import { toUserPublicView } from '../../profile-colab/mappers/colab-public.mapper';

// Reseña visible en el perfil público: sin dirección ni coordenadas del cliente.
export function toReviewPublicView(review: CommentRequest) {
  return {
    id: review.id,
    rating: review.rating,
    comment: review.comment,
    creationDate: review.creationDate,
    user: toUserPublicView(review.user),
    serviceRequest: {
      occupation: {
        id: review.serviceRequest.occupation.id,
        name: review.serviceRequest.occupation.name,
      },
    },
  };
}