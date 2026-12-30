import '../models/post_comment_model.dart';
import 'comments_service.dart';

class CommentsRepository {
  final CommentsService _service;

  CommentsRepository(this._service);

  Future<List<PostCommentModel>> getComments(String postId) {
    return _service.getComments(postId);
  }

  Future<PostCommentModel> createComment({
    required String postId,
    required String comment,
    String? parentCommentId,
  }) {
    return _service.createComment(
      postId: postId,
      comment: comment,
      parentCommentId: parentCommentId,
    );
  }
}
