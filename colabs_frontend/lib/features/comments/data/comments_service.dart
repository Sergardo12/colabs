import 'package:dio/dio.dart';
import '../models/post_comment_model.dart';

class CommentsService {
  final Dio _dio;

  CommentsService(this._dio);

  Future<List<PostCommentModel>> getComments(String postId) async {
    final response = await _dio.get('/posts/$postId/comments');
    final raw = response.data as List<dynamic>;
    return raw
        .map((item) => PostCommentModel.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<PostCommentModel> createComment({
    required String postId,
    required String comment,
    String? parentCommentId,
  }) async {
    final response = await _dio.post(
      '/posts/$postId/comments',
      data: {
        'comment': comment,
        if (parentCommentId != null) 'parentCommentId': parentCommentId,
      },
    );
    return PostCommentModel.fromJson(response.data as Map<String, dynamic>);
  }
}
