import 'package:equatable/equatable.dart';
import '../models/post_comment_model.dart';

enum CommentsStatus { initial, loading, loaded, error }

class CommentsState extends Equatable {
  final CommentsStatus status;
  final List<PostCommentModel> comments;
  final bool isSubmitting;
  final String? loadError;
  final String? submitError;
  final int successCount;

  const CommentsState({
    this.status = CommentsStatus.initial,
    this.comments = const [],
    this.isSubmitting = false,
    this.loadError,
    this.submitError,
    this.successCount = 0,
  });

  int get totalCount => comments.length;

  CommentsState copyWith({
    CommentsStatus? status,
    List<PostCommentModel>? comments,
    bool? isSubmitting,
    String? loadError,
    Object? submitError = _sentinel,
    int? successCount,
  }) {
    return CommentsState(
      status: status ?? this.status,
      comments: comments ?? this.comments,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      loadError: loadError,
      submitError: identical(submitError, _sentinel)
          ? this.submitError
          : submitError as String?,
      successCount: successCount ?? this.successCount,
    );
  }

  @override
  List<Object?> get props => [
        status,
        comments,
        isSubmitting,
        loadError,
        submitError,
        successCount,
      ];

  static const Object _sentinel = Object();
}
