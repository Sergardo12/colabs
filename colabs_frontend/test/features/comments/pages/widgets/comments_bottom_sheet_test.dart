import 'package:colabs_frontend/core/theme/app_theme.dart';
import 'package:colabs_frontend/features/comments/data/comments_repository.dart';
import 'package:colabs_frontend/features/comments/data/comments_service.dart';
import 'package:colabs_frontend/features/comments/models/post_comment_model.dart';
import 'package:colabs_frontend/features/comments/pages/widgets/comments_bottom_sheet.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _SheetFakeRepository extends CommentsRepository {
  _SheetFakeRepository() : super(CommentsService(Dio()));

  @override
  Future<List<PostCommentModel>> getComments(String postId) async {
    return [
      PostCommentModel(
        id: 'c1',
        postId: postId,
        userId: 'u1',
        parentCommentId: null,
        comment: '¡Buen trabajo!',
        creationDate: DateTime.utc(2026, 12, 29, 10),
        user: const PostCommentAuthor(
          id: 'u1',
          name: 'Ana',
          lastName: 'Pérez',
        ),
      ),
    ];
  }
}

void main() {
  for (final entry in {
    'claro': AppTheme.light,
    'oscuro': AppTheme.dark,
  }.entries) {
    testWidgets('BottomSheet se lee sin overflow en modo ${entry.key}',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        RepositoryProvider<CommentsRepository>.value(
          value: _SheetFakeRepository(),
          child: MaterialApp(
            theme: entry.value,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showCommentsBottomSheet(
                    context,
                    postId: 'p1',
                  ),
                  child: const Text('Abrir'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.text('Comentarios'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('¡Buen trabajo!'), findsOneWidget);
      expect(find.text('Responder'), findsOneWidget);
      expect(find.text('Escribe un comentario...'), findsOneWidget);
      expect(find.byTooltip('Enviar comentario'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('BottomSheet mantiene el composer visible con teclado abierto',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      RepositoryProvider<CommentsRepository>.value(
        value: _SheetFakeRepository(),
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showCommentsBottomSheet(
                  context,
                  postId: 'p1',
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();

    final buttonRect = tester.getRect(find.byTooltip('Enviar comentario'));
    expect(buttonRect.bottom, lessThanOrEqualTo(800 - 300));
    expect(tester.takeException(), isNull);
  });
}
