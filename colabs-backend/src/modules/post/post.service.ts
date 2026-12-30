import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm'; // 1. Decorador
import { Repository } from 'typeorm';  
import { Post } from './entities/post.entity';
import { PostLike } from './entities/post-like.entity';
import { PostComment } from './entities/post-comment.entity';
import { ProfileColab } from '../profile-colab/entities/profile-colab.entity';
import { CreatePostDto } from './dto/create-post.dto';
import { CreatePostCommentDto } from './dto/create-post-comment.dto';
import { StorageService } from '../storage/storage.service';
import { UploadKind } from '../storage/dto/presign-upload.dto';
import { toPostCommentPublicView, toPostPublicView } from './mappers/post-public.mapper';

@Injectable()
export class PostService {
  constructor(
    @InjectRepository(Post)
    private postRepository: Repository<Post>,

    @InjectRepository(PostLike)
    private postLikeRepository: Repository<PostLike>,

    @InjectRepository(PostComment)
    private postCommentRepository: Repository<PostComment>,

    @InjectRepository(ProfileColab)
    private profileColabRepository: Repository<ProfileColab>,

    private storageService: StorageService,
  ) {}

  async create(userId: string, dto: CreatePostDto) {
    const profile = await this.profileColabRepository.findOne({
      where: { userId },
    });

    if (!profile) {
      throw new ForbiddenException(
        'Solo los colaboradores pueden publicar posts',
      );
    }
    // Validamos que las URLs de media sean propiedad del usuario y sean públicas
    await this.storageService.assertOwnedPublicUploads(
      userId,
      UploadKind.POST,
      dto.media,
    );

    const post = this.postRepository.create({
      profileColabId: profile.id,
      description: dto.description,
      media: dto.media ?? [],
      price: dto.price,
      status: 'active',
    });

    return this.postRepository.save(post);
  }

  async findFeed(
    userId: string,
    page: number = 1,
    limit: number = 10,
    profileColabId?: string,
  ) {
    const where: any = { status: 'active' };
    if (profileColabId) {
      where.profileColabId = profileColabId;
    }

    const [posts, total] = await this.postRepository.findAndCount({
      where,
      relations: [
        'profileColab',
        'profileColab.user',
        'profileColab.occupations',
        'likes',
        'comments',
      ],
      order: { creationDate: 'DESC' },
      skip: (page - 1) * limit,
      take: limit,
    });

    // Agrega si el usuario actual dio like
    return {
      data: this.mapPosts(posts, userId),
      total,
      page,
      lastPage: Math.ceil(total / limit),
    };
  }

  /// Mapeo compartido — garantiza el mismo shape en feed y favoritos
  private mapPosts(posts: Post[], userId: string) {
  return posts.map((post) => toPostPublicView(post, userId));
}

  /// Posts likeados por el usuario, ordenados del like más reciente
  async findFavorites(userId: string, page: number = 1, limit: number = 10) {
    const [likes, total] = await this.postLikeRepository.findAndCount({
      where: { userId, post: { status: 'active' } },
      relations: [
        'post',
        'post.profileColab',
        'post.profileColab.user',
        'post.profileColab.occupations',
        'post.likes',
        'post.comments',
      ],
      order: { createdAt: 'DESC' },
      skip: (page - 1) * limit,
      take: limit,
    });

    const posts = likes.map((like) => like.post);

    return {
      data: this.mapPosts(posts, userId),
      total,
      page,
      lastPage: Math.ceil(total / limit),
    };
  }

  async findOne(id: string, userId: string) {
    const post = await this.postRepository.findOne({
      where: { id, status: 'active' },
      relations: [
        'profileColab',
        'profileColab.user',
        'profileColab.occupations',
        'likes',
        'comments',
        'comments.user',
      ],
    });

    if (!post) throw new NotFoundException('Post no encontrado');

    const comments = post.comments
      .filter((comment) => comment.status === 'active')
      .sort(
        (a, b) =>
          new Date(b.creationDate).getTime() - new Date(a.creationDate).getTime(),
      );

    return {
      ...toPostPublicView(post, userId),
      comments: comments.map(toPostCommentPublicView),
    };
  }

  async remove(id: string, userId: string) {
    const profile = await this.profileColabRepository.findOne({
      where: { userId },
    });

    if (!profile)
      throw new ForbiddenException('No tienes perfil de colaborador');

    const post = await this.postRepository.findOne({
      where: { id, profileColabId: profile.id },
    });

    if (!post)
      throw new NotFoundException('Post no encontrado o no te pertenece');

    post.status = 'inactive';
    return this.postRepository.save(post);
  }

  async like(postId: string, userId: string) {
    const post = await this.postRepository.findOne({
      where: { id: postId, status: 'active' },
    });

    if (!post) throw new NotFoundException('Post no encontrado');

    const existing = await this.postLikeRepository.findOne({
      where: { postId, userId },
    });

    if (existing) throw new ForbiddenException('Ya diste like a este post');

    const like = this.postLikeRepository.create({ postId, userId });
    return this.postLikeRepository.save(like);
  }

  async unlike(postId: string, userId: string) {
    const like = await this.postLikeRepository.findOne({
      where: { postId, userId },
    });

    if (!like) throw new NotFoundException('No has dado like a este post');

    return this.postLikeRepository.remove(like);
  }

  async addComment(postId: string, userId: string, dto: CreatePostCommentDto) {
    const post = await this.postRepository.findOne({
      where: { id: postId, status: 'active' },
    });

    if (!post) throw new NotFoundException('Post no encontrado');

    const text = dto.comment.trim();
    if (!text || text.length > 500) {
      throw new BadRequestException(
        'El comentario debe tener entre 1 y 500 caracteres',
      );
    }

    let parentCommentId: string | null = null;
    if (dto.parentCommentId) {
      const parent = await this.postCommentRepository.findOne({
        where: { id: dto.parentCommentId, status: 'active' },
      });

      if (!parent || parent.status !== 'active' || parent.postId !== postId) {
        throw new BadRequestException('Comentario padre no válido');
      }

      parentCommentId = parent.parentCommentId ?? parent.id;
    }

    const comment = this.postCommentRepository.create({
      postId,
      userId,
      comment: text,
      parentCommentId,
    });

    const saved = await this.postCommentRepository.save(comment);
    const created = await this.postCommentRepository.findOne({
      where: { id: saved.id },
      relations: ['user'],
    });

    if (!created) throw new NotFoundException('Comentario no encontrado');

    return toPostCommentPublicView(created);
  }

  async findComments(postId: string) {
    const comments = await this.postCommentRepository.find({
      where: { postId, status: 'active' },
      relations: ['user'],
      order: { creationDate: 'DESC' },
    });

    return comments.map(toPostCommentPublicView);
  }
}
