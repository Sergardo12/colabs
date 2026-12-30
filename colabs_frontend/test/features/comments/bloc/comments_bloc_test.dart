import 'package:colabs_frontend/features/comments/bloc/comments_bloc.dart';
import 'package:colabs_frontend/features/comments/bloc/comments_event.dart';
import 'package:colabs_frontend/features/comments/bloc/comments_state.dart';
import 'package:colabs_frontend/features/comments/data/comments_repository.dart';
import 'package:colabs_frontend/features/comments/data/comments_service.dart';
import 'package:colabs_frontend/features/comments/models/post_comment_model.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeCommentsRepository extends CommentsRepository {
  FakeCommentsRepository() : super(CommentsService(Dio()));

  List<PostCommentModel> comments = [];
  Object? loadError;
  Object? sendError;
  String? lastComment;
  String? lastParentCommentId;
  int createCalls = 0;

  @override
  Future<List<PostCommentModel>> getComments(String postId) async {
    if (loadError != null) throw loadError!;
    return List<PostCommentModel>.from(comments);
  }

  @override
  Future<PostCommentModel> createComment({
    required String postId,
    required String comment,
    String? parentCommentId,
  }) async {
    createCalls++;
    lastComment = comment;
    lastParentCommentId = parentCommentId;
    if (sendError != null) throw sendError!;
    final created = PostCommentModel(
      id: 'created-$createCalls',
      postId: postId,
      userId: 'u1',
      parentCommentId: parentCommentId,
      comment: comment,
      creationDate: DateTime.utc(2026, 12, 29, 12),
      user: const PostCommentAuthor(
        id: 'u1',
        name: 'Ana',
        lastName: 'Pérez',
      ),
    );
    comments.add(created);
    return created;
  }
}

PostCommentModel makeComment({
  required String id,
  required DateTime creationDate,
  String? parentCommentId,
  String comment = 'Comentario',
  String name = 'Ana',
}) {
  return PostCommentModel(
    id: id,
    postId: 'p1',
    userId: 'u-$id',
    parentCommentId: parentCommentId,
    comment: comment,
    creationDate: creationDate,
    user: PostCommentAuthor(id: 'u-$id', name: name, lastName: 'Pérez'),
  );
}

Future<void> pumpBloc() =>
    Future<void>.delayed(const Duration(milliseconds: 0));

void main() {
  late FakeCommentsRepository repository;
  late CommentsBloc bloc;

  setUp(() {
    repository = FakeCommentsRepository();
    bloc = CommentsBloc(repository: repository);
  });

  tearDown(() => bloc.close());

  test('carga los comentarios y expone el total', () async {
    repository.comments = [
      makeComment(id: 'c1', creationDate: DateTime.utc(2026, 12, 1)),
    ];

    bloc.add(const CommentsLoadRequested(postId: 'p1'));
    await pumpBloc();

    expect(bloc.state.status, CommentsStatus.loaded);
    expect(bloc.state.totalCount, 1);
    expect(bloc.state.comments.single.id, 'c1');
  });

  test('error de carga permite reintentar', () async {
    repository.loadError = Exception('sin conexión');
    bloc.add(const CommentsLoadRequested(postId: 'p1'));
    await pumpBloc();

    expect(bloc.state.status, CommentsStatus.error);
    expect(bloc.state.loadError, isNotEmpty);

    repository.loadError = null;
    repository.comments = [
      makeComment(id: 'c1', creationDate: DateTime.utc(2026, 12, 1)),
    ];
    bloc.add(const CommentsLoadRequested(postId: 'p1'));
    await pumpBloc();

    expect(bloc.state.status, CommentsStatus.loaded);
    expect(bloc.state.totalCount, 1);
  });

  test('envía con trim, agrega el comentario y notifica éxito', () async {
    bloc.add(const CommentsLoadRequested(postId: 'p1'));
    await pumpBloc();

    bloc.add(
      const CommentSendRequested(
        postId: 'p1',
        text: '  ¡Buen trabajo!  \n',
      ),
    );
    await pumpBloc();

    expect(repository.lastComment, '¡Buen trabajo!');
    expect(repository.lastParentCommentId, isNull);
    expect(bloc.state.status, CommentsStatus.loaded);
    expect(bloc.state.isSubmitting, isFalse);
    expect(bloc.state.submitError, isNull);
    expect(bloc.state.successCount, 1);
    expect(bloc.state.totalCount, 1);
    expect(bloc.state.comments.single.user.fullName, 'Ana Pérez');
  });

  test('ignora texto vacío o mayor a 500 caracteres', () async {
    bloc.add(const CommentsLoadRequested(postId: 'p1'));
    await pumpBloc();

    bloc.add(const CommentSendRequested(postId: 'p1', text: '  \n '));
    bloc.add(
      CommentSendRequested(postId: 'p1', text: 'a' * 501),
    );
    await pumpBloc();

    expect(repository.createCalls, 0);
    expect(bloc.state.successCount, 0);
  });

  test('envía respuesta con parentCommentId y conserva lista ante error', () async {
    repository.comments = [
      makeComment(id: 'c1', creationDate: DateTime.utc(2026, 12, 1)),
    ];
    bloc.add(const CommentsLoadRequested(postId: 'p1'));
    await pumpBloc();

    bloc.add(
      const CommentSendRequested(
        postId: 'p1',
        text: 'Gracias',
        parentCommentId: 'c1',
      ),
    );
    await pumpBloc();

    expect(repository.lastParentCommentId, 'c1');
    expect(bloc.state.successCount, 1);
    expect(bloc.state.comments.length, 2);

    repository.sendError = Exception('timeout');
    bloc.add(const CommentSendRequested(postId: 'p1', text: 'Otra'));
    await pumpBloc();

    expect(bloc.state.submitError, 'No se pudo enviar el comentario');
    expect(bloc.state.isSubmitting, isFalse);
    expect(bloc.state.comments.length, 2);
  });

  test('agrupa raíces DESC, respuestas ASC y huérfanos como raíz', () {
    final c1 = makeComment(
      id: 'c1',
      creationDate: DateTime.utc(2026, 12, 1, 10),
    );
    final c2 = makeComment(
      id: 'c2',
      creationDate: DateTime.utc(2026, 12, 2, 10),
    );
    final r1 = makeComment(
      id: 'r1',
      parentCommentId: 'c1',
      creationDate: DateTime.utc(2026, 12, 1, 11),
      name: 'Beto',
    );
    final r2 = makeComment(
      id: 'r2',
      parentCommentId: 'r1',
      creationDate: DateTime.utc(2026, 12, 1, 12),
      name: 'Carmen',
    );
    final orphan = makeComment(
      id: 'orphan',
      parentCommentId: 'missing',
      creationDate: DateTime.utc(2026, 12, 3, 10),
      name: 'Dana',
    );

    final threads = groupComments([r2, c1, orphan, r1, c2]);

    expect(
      threads.map((t) => t.root.id).toList(),
      ['orphan', 'c2', 'c1'],
    );
    expect(
      threads.last.replies.map((r) => r.id).toList(),
      ['r1', 'r2'],
    );
  });
}
