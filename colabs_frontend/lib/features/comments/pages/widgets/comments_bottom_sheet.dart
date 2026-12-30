import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_sizes.dart';
import '../../bloc/comments_bloc.dart';
import '../../bloc/comments_event.dart';
import '../../bloc/comments_state.dart';
import '../../data/comments_repository.dart';
import '../../models/post_comment_model.dart';

Future<void> showCommentsBottomSheet(
  BuildContext context, {
  required String postId,
  ValueChanged<int>? onCountChanged,
}) {
  final repository = context.read<CommentsRepository>();

  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppSizes.radiusL)),
    ),
    builder: (_) => BlocProvider<CommentsBloc>(
      create: (_) => CommentsBloc(repository: repository)
        ..add(CommentsLoadRequested(postId: postId)),
      child: _CommentsBottomSheet(
        postId: postId,
        onCountChanged: onCountChanged,
      ),
    ),
  );
}

class _CommentsBottomSheet extends StatefulWidget {
  final String postId;
  final ValueChanged<int>? onCountChanged;

  const _CommentsBottomSheet({
    required this.postId,
    this.onCountChanged,
  });

  @override
  State<_CommentsBottomSheet> createState() => _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends State<_CommentsBottomSheet> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  String? _replyToName;
  String? _replyToRootId;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() => setState(() {});

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty || text.length > CommentsBloc.maxCommentLength) return;
    if (state.isSubmitting) return;
    context.read<CommentsBloc>().add(
          CommentSendRequested(
            postId: widget.postId,
            text: text,
            parentCommentId: _replyToRootId,
          ),
        );
  }

  CommentsState get state => context.read<CommentsBloc>().state;

  void _startReply(PostCommentModel comment, String rootId) {
    final name = comment.user.fullName.isEmpty
        ? 'Usuario'
        : comment.user.fullName;
    setState(() {
      _replyToName = name;
      _replyToRootId = rootId;
    });
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    if (_replyToName == null && _replyToRootId == null) return;
    setState(() {
      _replyToName = null;
      _replyToRootId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final keyboardAndSafeBottom = media.viewInsets.bottom + media.padding.bottom;

    return BlocListener<CommentsBloc, CommentsState>(
      listenWhen: (previous, current) =>
          current.successCount != previous.successCount,
      listener: (context, current) {
        _controller.clear();
        _cancelReply();
        widget.onCountChanged?.call(current.totalCount);
      },
      child: AnimatedPadding(
        padding: EdgeInsets.only(bottom: keyboardAndSafeBottom),
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sheetHeight = math.min(
              constraints.maxHeight,
              media.size.height * 0.5,
            );
            return SizedBox(
              height: sheetHeight,
              child: Container(
                decoration: BoxDecoration(
                  color: context.colors.surface,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppSizes.radiusL),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: BlocBuilder<CommentsBloc, CommentsState>(
                  builder: (context, commentsState) =>
                      _buildBody(context, commentsState),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, CommentsState commentsState) {
    final threads = groupComments(commentsState.comments);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: AppSizes.paddingS),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.textSecondary.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.paddingM,
            AppSizes.paddingS,
            AppSizes.paddingM,
            AppSizes.paddingS,
          ),
          child: Row(
            children: [
              Text(
                'Comentarios',
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: AppSizes.fontL,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: AppSizes.paddingXS),
              Text(
                '(${commentsState.totalCount})',
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: AppSizes.fontM,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _buildList(context, commentsState, threads),
        ),
        if (commentsState.submitError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.paddingM,
              AppSizes.paddingXS,
              AppSizes.paddingM,
              AppSizes.paddingXS,
            ),
            child: Text(
              commentsState.submitError!,
              style: TextStyle(
                color: context.colors.error,
                fontSize: AppSizes.fontS,
              ),
            ),
          ),
        _buildComposer(context, commentsState),
      ],
    );
  }

  Widget _buildList(
    BuildContext context,
    CommentsState commentsState,
    List<CommentThread> threads,
  ) {
    if (commentsState.status == CommentsStatus.loading ||
        commentsState.status == CommentsStatus.initial) {
      return Center(
        child: CircularProgressIndicator(color: context.colors.primary),
      );
    }

    if (commentsState.status == CommentsStatus.error) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingM),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.error_outline,
                color: context.colors.error,
                size: 32,
              ),
              const SizedBox(height: AppSizes.paddingS),
              Text(
                commentsState.loadError ?? 'No se pudieron cargar los comentarios',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: AppSizes.fontM,
                ),
              ),
              const SizedBox(height: AppSizes.paddingM),
              OutlinedButton(
                onPressed: () => context.read<CommentsBloc>().add(
                      CommentsLoadRequested(postId: widget.postId),
                    ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: context.colors.primary),
                  foregroundColor: context.colors.primary,
                ),
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    if (threads.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.paddingM),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline,
                color: context.colors.textSecondary,
                size: 32,
              ),
              const SizedBox(height: AppSizes.paddingS),
              Text(
                'Aún no hay comentarios. Sé el primero en comentar.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: context.colors.textSecondary,
                  fontSize: AppSizes.fontM,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.paddingM,
        AppSizes.paddingS,
        AppSizes.paddingM,
        AppSizes.paddingM,
      ),
      itemCount: threads.length,
      separatorBuilder: (_, __) => const SizedBox(height: 15),
      itemBuilder: (context, index) {
        final thread = threads[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _CommentTile(
              comment: thread.root,
              isReply: false,
              onReply: () => _startReply(thread.root, thread.root.id),
            ),
            if (thread.replies.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(
                  left: AppSizes.paddingXL,
                  top: AppSizes.paddingS,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final reply in thread.replies)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSizes.paddingS),
                        child: _CommentTile(
                          comment: reply,
                          isReply: true,
                          onReply: () => _startReply(reply, thread.root.id),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildComposer(BuildContext context, CommentsState commentsState) {
    final text = _controller.text.trim();
    final canSend = text.isNotEmpty &&
        text.length <= CommentsBloc.maxCommentLength &&
        !commentsState.isSubmitting;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.paddingM,
        AppSizes.paddingS,
        AppSizes.paddingM,
        AppSizes.paddingS,
      ),
      decoration: BoxDecoration(
        color: context.colors.surface,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_replyToName != null)
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Respondiendo a $_replyToName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.colors.primary,
                      fontSize: AppSizes.fontS,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  icon: Icon(Icons.close, color: context.colors.textSecondary),
                  onPressed: _cancelReply,
                ),
              ],
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: CommentsBloc.maxCommentLength,
                  maxLengthEnforcement: MaxLengthEnforcement.enforced,
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  style: TextStyle(
                    color: context.colors.textPrimary,
                    fontSize: AppSizes.fontM,
                  ),
                  decoration: InputDecoration(
                    counterText: '',
                    hintText: 'Escribe un comentario...',
                    hintStyle: TextStyle(
                      color: context.colors.textSecondary,
                      fontSize: AppSizes.fontM,
                    ),
                    filled: true,
                    fillColor: context.colors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.paddingM,
                      vertical: AppSizes.paddingS,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusM),
                      borderSide: BorderSide(
                        color: Theme.of(context).dividerColor,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusM),
                      borderSide: BorderSide(
                        color: Theme.of(context).dividerColor,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppSizes.radiusM),
                      borderSide: BorderSide(color: context.colors.primary),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.paddingS),
              IconButton(
                onPressed: canSend ? _submit : null,
                tooltip: 'Enviar comentario',
                style: IconButton.styleFrom(
                  backgroundColor: canSend
                      ? context.colors.primary
                      : context.colors.textSecondary.withValues(alpha: 0.2),
                  foregroundColor: canSend
                      ? context.colors.white
                      : context.colors.textSecondary,
                  minimumSize: const Size(44, 44),
                ),
                icon: commentsState.isSubmitting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: context.colors.textSecondary,
                        ),
                      )
                    : const Icon(Icons.send_rounded, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final PostCommentModel comment;
  final bool isReply;
  final VoidCallback onReply;

  const _CommentTile({
    required this.comment,
    required this.isReply,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context) {
    final name = comment.user.fullName.isEmpty
        ? 'Usuario'
        : comment.user.fullName;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CommentAvatar(
          author: comment.user,
          radius: isReply ? 16 : 18,
        ),
        const SizedBox(width: AppSizes.paddingS),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: AppSizes.fontM,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                comment.comment,
                style: TextStyle(
                  color: context.colors.textPrimary,
                  fontSize: AppSizes.fontM,
                ),
              ),
              const SizedBox(height: AppSizes.paddingXS),
              GestureDetector(
                onTap: onReply,
                behavior: HitTestBehavior.opaque,
                child: Text(
                  'Responder',
                  style: TextStyle(
                    color: context.colors.primary,
                    fontSize: AppSizes.fontS,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CommentAvatar extends StatelessWidget {
  final PostCommentAuthor author;
  final double radius;

  const _CommentAvatar({required this.author, required this.radius});

  @override
  Widget build(BuildContext context) {
    final initialsStyle = TextStyle(
      color: context.colors.primary,
      fontSize: radius * 0.8,
      fontWeight: FontWeight.w700,
    );
    final imageUrl = author.imageProfile?.trim();

    return CircleAvatar(
      radius: radius,
      backgroundColor: context.colors.primary.withValues(alpha: 0.15),
      child: ClipOval(
        child: imageUrl == null || imageUrl.isEmpty
            ? Center(child: Text(author.initials, style: initialsStyle))
            : Image.network(
                imageUrl,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Center(child: Text(author.initials, style: initialsStyle)),
              ),
      ),
    );
  }
}
