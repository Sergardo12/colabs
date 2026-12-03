import { Conversation } from '../entities/conversation.entity';
import {
  toColabPublicView,
  toUserPublicView,
} from '../../profile-colab/mappers/colab-public.mapper';

export function toConversationView(conversation: Conversation) {
  return {
    id: conversation.id,
    status: conversation.status,
    createdAt: conversation.createdAt,
    userId: conversation.userId,
    profileColabId: conversation.profileColabId,
    postId: conversation.postId ?? null,
    serviceRequestId: conversation.serviceRequestId ?? null,
    profileColab: toColabPublicView(conversation.profileColab),
    user: conversation.user ? toUserPublicView(conversation.user) : undefined,
    post: conversation.post,
  };
}