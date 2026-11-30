import { ProfileColab } from '../entities/profile-colab.entity';
import { User } from '../../users/entities/user.entity';

export interface UserPublicView {
  id: string;
  name: string;
  lastName: string;
  imageProfile: string | null;
}

export interface ColabBasicView {
  id: string;
  userId: string;
  description: string | null;
  experience: string | null;
  verificationStatus: string;
  occupations?: { id: string; name: string; image: string | null }[];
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


export interface ColabPublicView extends ColabBasicView {
  user: UserPublicView;
}

/** Datos públicos del colaborador, sin el usuario (para cuando ya viene anidado en él). */
export function toColabBasicView(profile: ProfileColab): ColabBasicView {
  return {
    id: profile.id,
    userId: profile.userId,
    description: profile.description ?? null,
    experience: profile.experience ?? null,
    verificationStatus: profile.verificationStatus,
    occupations: profile.occupations?.map((o) => ({
      id: o.id,
      name: o.name,
      image: o.image ?? null,
    })),
  };
}

export function toColabPublicView(profile: ProfileColab): ColabPublicView {
  return {
    ...toColabBasicView(profile),
    user: toUserPublicView(profile.user),
  };
}