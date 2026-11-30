import { Post } from '../entities/post.entity';
import { PostComment } from '../entities/post-comment.entity';
import {
  toColabPublicView,
  toUserPublicView,
} from '../../profile-colab/mappers/colab-public.mapper';

export function toPostCommentPublicView(comment: PostComment) {
  return {
    id: comment.id,
    postId: comment.postId,
    userId: comment.userId,
    comment: comment.comment,
    creationDate: comment.creationDate,
    user: toUserPublicView(comment.user),
  };
}

export function toPostPublicView(post: Post, currentUserId: string) {
  return {
    id: post.id,
    status: post.status,
    createdAt: post.createdAt,
    profileColabId: post.profileColabId,
    description: post.description,
    price: post.price,
    media: post.media,
    creationDate: post.creationDate,
    profileColab: toColabPublicView(post.profileColab),
    likesCount: post.likes?.length ?? 0,
    commentsCount: post.comments?.length ?? 0,
    isLiked: post.likes?.some((like) => like.userId === currentUserId) ?? false,
  };
}