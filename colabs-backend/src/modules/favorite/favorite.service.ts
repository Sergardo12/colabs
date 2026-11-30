import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { Repository } from 'typeorm';
import { UserFavorite } from './entities/user-favorite.entity';
import { ProfileColab } from '../profile-colab/entities/profile-colab.entity';
import { addAvgRatingSelect, ratingsByColabId } from '../profile-colab/helpers/avg-rating.helper';
import { toColabPublicView } from '../profile-colab/mappers/colab-public.mapper';

@Injectable()
export class FavoriteService {
  constructor(
    @InjectRepository(UserFavorite)
    private favoriteRepository: Repository<UserFavorite>,

    @InjectRepository(ProfileColab)
    private profileColabRepository: Repository<ProfileColab>,
  ) {}

  async findMyFavorites(userId: string) {
    const favorites = await this.favoriteRepository.find({
      where: { userId },
      order: { createdAt: 'DESC' },
    });

    const ids = favorites.map((f) => f.profileColabId);

    if (ids.length === 0) {
      return { data: [] };
    }

        const qb = this.profileColabRepository
      .createQueryBuilder('profile')
      .leftJoinAndSelect('profile.user', 'user')
      .leftJoinAndSelect('profile.occupations', 'occupation')
      .where('profile.id IN (:...ids)', { ids })
      .andWhere('profile.status = :status', { status: 'active' });

    addAvgRatingSelect(qb, 'profile');

    const { entities, raw } = await qb.getRawAndEntities();
    const ratings = ratingsByColabId(raw, 'profile');

    // Mantiene el orden en que fueron agregados a favoritos
    const byId = new Map(entities.map((p) => [p.id, p]));

    const data = ids
      .map((id) => byId.get(id))
      .filter((p): p is ProfileColab => p !== undefined)
      .map((p) => ({
        ...toColabPublicView(p),
        avgRating: ratings.get(p.id) ?? 0,
      }));

    return { data };
  }

  async add(userId: string, profileColabId: string) {
    const profile = await this.profileColabRepository.findOne({
      where: { id: profileColabId, status: 'active' },
    });

    if (!profile) {
      throw new NotFoundException('Colaborador no encontrado');
    }

    // Idempotente — si ya es favorito no duplica
    const existing = await this.favoriteRepository.findOne({
      where: { userId, profileColabId },
    });

    if (existing) return existing;

    const favorite = this.favoriteRepository.create({
      userId,
      profileColabId,
    });

    return this.favoriteRepository.save(favorite);
  }

  async remove(userId: string, profileColabId: string) {
    const favorite = await this.favoriteRepository.findOne({
      where: { userId, profileColabId },
    });

    // Idempotente — quitar algo que ya no está no falla
    if (!favorite) return { message: 'Eliminado de favoritos' };

    await this.favoriteRepository.remove(favorite);

    return { message: 'Eliminado de favoritos' };
  }
}
