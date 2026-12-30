import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/comments_repository.dart';
import '../models/post_comment_model.dart';
import 'comments_event.dart';
import 'comments_state.dart';

class CommentsBloc extends Bloc<CommentsEvent, CommentsState> {
  static const int maxCommentLength = 500;
  final CommentsRepository _repository;

  CommentsBloc({required this._repository}) : super(const CommentsState()) {
    on<CommentsLoadRequested>(_onLoad);
    on<CommentSendRequested>(_onSend);
  }

  Future<void> _onLoad(
    CommentsLoadRequested event,
    Emitter<CommentsState> emit,
  ) async {
    emit(
      state.copyWith(
        status: CommentsStatus.loading,
        loadError: null,
        submitError: null,
        isSubmitting: false,
      ),
    );
    try {
      final comments = await _repository.getComments(event.postId);
      emit(
        state.copyWith(
          status: CommentsStatus.loaded,
          comments: comments,
          loadError: null,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          status: CommentsStatus.error,
          comments: const [],
          loadError: 'No se pudieron cargar los comentarios',
        ),
      );
    }
  }

  Future<void> _onSend(
    CommentSendRequested event,
    Emitter<CommentsState> emit,
  ) async {
    final text = event.text.trim();
    if (state.status != CommentsStatus.loaded ||
        state.isSubmitting ||
        text.isEmpty ||
        text.length > maxCommentLength) {
      return;
    }

    emit(state.copyWith(isSubmitting: true, submitError: null));
    try {
      final created = await _repository.createComment(
        postId: event.postId,
        comment: text,
        parentCommentId: event.parentCommentId,
      );
      emit(
        state.copyWith(
          status: CommentsStatus.loaded,
          comments: List<PostCommentModel>.from(state.comments)..add(created),
          isSubmitting: false,
          submitError: null,
          successCount: state.successCount + 1,
        ),
      );
    } catch (_) {
      emit(
        state.copyWith(
          isSubmitting: false,
          submitError: 'No se pudo enviar el comentario',
        ),
      );
    }
  }
}
