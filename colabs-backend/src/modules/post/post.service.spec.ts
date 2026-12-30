import { BadRequestException, NotFoundException } from '@nestjs/common';
import { PostService } from './post.service';
import { PostComment } from './entities/post-comment.entity';
import { User } from '../users/entities/user.entity';

const user = {
  id: 'u1',
  name: 'Ana',
  lastName: 'Pérez',
  imageProfile: 'https://example.com/ana.png',
} as User;

const postId = 'p1';
const userId = 'u1';

function makeComment(overrides: Partial<PostComment> = {}): PostComment {
  return {
    id: 'c1',
    postId,
    userId,
    parentCommentId: null,
    comment: 'Excelente trabajo',
    creationDate: new Date('2026-12-01T10:00:00.000Z'),
    status: 'active',
    user,
    ...overrides,
  } as PostComment;
}

describe('PostService - comentarios', () => {
  let service: PostService;
  let postRepository: any;
  let postLikeRepository: any;
  let postCommentRepository: any;
  let profileColabRepository: any;
  let storageService: any;

  beforeEach(() => {
    postRepository = { findOne: jest.fn(), findAndCount: jest.fn() };
    postLikeRepository = { findAndCount: jest.fn() };
    postCommentRepository = {
      find: jest.fn(),
      findOne: jest.fn(),
      create: jest.fn((value) => ({ ...value, id: 'c1' })),
      save: jest.fn(async (value) => value),
    };
    profileColabRepository = { findOne: jest.fn() };
    storageService = { assertOwnedPublicUploads: jest.fn() };

    service = new PostService(
      postRepository,
      postLikeRepository,
      postCommentRepository,
      profileColabRepository,
      storageService,
    );
  });

  it('guarda el comentario con trim y devuelve parentCommentId y user', async () => {
    postRepository.findOne.mockResolvedValue({ id: postId, status: 'active' });
    const created = makeComment({ comment: 'Excelente trabajo' });
    postCommentRepository.findOne.mockResolvedValue(created);

    const result = await service.addComment(postId, userId, {
      comment: '   Excelente trabajo  \n',
    });

    expect(postCommentRepository.create).toHaveBeenCalledWith({
      postId,
      userId,
      comment: 'Excelente trabajo',
      parentCommentId: null,
    });
    expect(postCommentRepository.findOne).toHaveBeenCalledWith({
      where: { id: 'c1' },
      relations: ['user'],
    });
    expect(result).toEqual({
      id: 'c1',
      postId,
      userId,
      parentCommentId: null,
      comment: 'Excelente trabajo',
      creationDate: created.creationDate,
      user: {
        id: 'u1',
        name: 'Ana',
        lastName: 'Pérez',
        imageProfile: 'https://example.com/ana.png',
      },
    });
  });

  it('rechaza comentarios vacíos o de más de 500 caracteres', async () => {
    postRepository.findOne.mockResolvedValue({ id: postId, status: 'active' });

    await expect(
      service.addComment(postId, userId, { comment: '   \n  ' }),
    ).rejects.toBeInstanceOf(BadRequestException);
    await expect(
      service.addComment(postId, userId, { comment: 'a'.repeat(501) }),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(postCommentRepository.create).not.toHaveBeenCalled();
  });

  it('rechaza comentarios si el post no existe o no está activo', async () => {
    postRepository.findOne.mockResolvedValue(null);

    await expect(
      service.addComment(postId, userId, { comment: 'Hola' }),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(postCommentRepository.create).not.toHaveBeenCalled();
  });

  it('normaliza la respuesta a la raíz cuando el padre es una respuesta', async () => {
    postRepository.findOne.mockResolvedValue({ id: postId, status: 'active' });
    postCommentRepository.findOne
      .mockResolvedValueOnce(
        makeComment({ id: 'reply-1', parentCommentId: 'root-1' }),
      )
      .mockResolvedValueOnce(
        makeComment({ id: 'c1', parentCommentId: 'root-1' }),
      );

    const result = await service.addComment(postId, userId, {
      comment: 'Gracias',
      parentCommentId: 'reply-1',
    });

    expect(postCommentRepository.create).toHaveBeenCalledWith({
      postId,
      userId,
      comment: 'Gracias',
      parentCommentId: 'root-1',
    });
    expect(result.parentCommentId).toBe('root-1');
  });

  it('rechaza padres inexistentes, inactivos o de otro post', async () => {
    postRepository.findOne.mockResolvedValue({ id: postId, status: 'active' });

    postCommentRepository.findOne.mockResolvedValueOnce(null);
    await expect(
      service.addComment(postId, userId, {
        comment: 'Hola',
        parentCommentId: '00000000-0000-4000-8000-000000000001',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    postCommentRepository.findOne.mockResolvedValueOnce(
      makeComment({ id: 'c2', status: 'inactive' }),
    );
    await expect(
      service.addComment(postId, userId, {
        comment: 'Hola',
        parentCommentId: 'c2',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    postCommentRepository.findOne.mockResolvedValueOnce(
      makeComment({ id: 'c3', postId: 'other-post' }),
    );
    await expect(
      service.addComment(postId, userId, {
        comment: 'Hola',
        parentCommentId: 'c3',
      }),
    ).rejects.toBeInstanceOf(BadRequestException);

    expect(postCommentRepository.create).not.toHaveBeenCalled();
  });

  it('findComments filtra activos y mapea autor y parentCommentId', async () => {
    postCommentRepository.find.mockResolvedValue([
      makeComment({ id: 'c2', parentCommentId: 'c1', comment: 'Gracias' }),
    ]);

    const result = await service.findComments(postId);

    expect(postCommentRepository.find).toHaveBeenCalledWith({
      where: { postId, status: 'active' },
      relations: ['user'],
      order: { creationDate: 'DESC' },
    });
    expect(result[0].parentCommentId).toBe('c1');
    expect(result[0].user.name).toBe('Ana');
  });

  it('commentsCount y comments solo consideran comentarios activos', async () => {
    const active = makeComment({ id: 'c1' });
    const inactive = makeComment({ id: 'c2', status: 'inactive' });
    const profileColab = {
      id: 'pc1',
      userId: 'u1',
      description: null,
      experience: null,
      verificationStatus: 'verified',
      occupations: [],
      user,
    };

    postRepository.findOne.mockResolvedValue({
      id: postId,
      status: 'active',
      createdAt: new Date('2026-12-01T09:00:00.000Z'),
      profileColabId: 'pc1',
      description: 'Pintura',
      price: '100',
      media: [],
      creationDate: new Date('2026-12-01T09:00:00.000Z'),
      profileColab,
      likes: [],
      comments: [active, inactive],
    });

    const detail = await service.findOne(postId, 'u2');
    expect(detail.commentsCount).toBe(1);
    expect(detail.comments).toHaveLength(1);
    expect(detail.comments[0].id).toBe('c1');

    postRepository.findAndCount.mockResolvedValue([
      [
        {
          id: postId,
          status: 'active',
          createdAt: new Date('2026-12-01T09:00:00.000Z'),
          profileColabId: 'pc1',
          description: 'Pintura',
          price: '100',
          media: [],
          creationDate: new Date('2026-12-01T09:00:00.000Z'),
          profileColab,
          likes: [],
          comments: [active, inactive],
        },
      ],
      1,
    ]);

    const feed = await service.findFeed('u2');
    expect(feed.data[0].commentsCount).toBe(1);
  });
});
