import { User } from '../entities/user.entity';
import {
  toColabBasicView,
  toUserPublicView,
} from '../../profile-colab/mappers/colab-public.mapper';

export function toPublicProfileView(user: User) {
  return {
    ...toUserPublicView(user),
    registrationDate: user.registrationDate,
    profileColab:
    user.profileColab?.status === 'active'
        ? toColabBasicView(user.profileColab)
        : undefined,
  };
}

