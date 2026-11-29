import { ProfileColab } from '../entities/profile-colab.entity';
import { User } from '../../users/entities/user.entity';

export interface UserPublicView {
  id: string;
  name: string;
  lastName: string;
  imageProfile: string | null;
}

export interface ColabPublicView {
  id: string;
  userId: string;
  description: string | null;
  experience: string | null;
  verificationStatus: string;
  occupations?: { id: string; name: string; image: string | null }[];
  user: UserPublicView;
}

// que datos se muestran entre usuario
export function toUserPublicView(user: User): UserPublicView {
  return {
    id: user.id,
    name: user.name,
    lastName: user.lastName,
    imageProfile: user.imageProfile ?? null,
  };
}

/**
 * Única definición de qué datos de un colaborador ve otro usuario.
 * Lista de permitidos: una columna nueva en la entidad NO sale en la API
 * hasta que se agregue aquí a propósito.
 */
export function toColabPublicView(profile: ProfileColab): ColabPublicView {
  return {
    id: profile.id,
    userId: profile.userId,
    description: profile.description ?? null,
    experience: profile.experience ?? null,
    verificationStatus: profile.verificationStatus,
    // Solo se incluye si la consulta cargó la relación
    occupations: profile.occupations?.map((o) => ({
      id: o.id,
      name: o.name,
      image: o.image ?? null,
    })),
    user: toUserPublicView(profile.user),
  };
}