class PostCommentAuthor {
  final String id;
  final String name;
  final String lastName;
  final String? imageProfile;

  const PostCommentAuthor({
    required this.id,
    required this.name,
    required this.lastName,
    this.imageProfile,
  });

  factory PostCommentAuthor.fromJson(Map<String, dynamic> json) {
    return PostCommentAuthor(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      lastName: (json['lastName'] as String?) ?? '',
      imageProfile: json['imageProfile'] as String?,
    );
  }

  String get fullName => '$name $lastName'.trim();

  String get initials {
    final parts = '$name $lastName'.trim().split(RegExp(r'\s+'));
    final first = parts.isNotEmpty ? parts.first : '';
    final last = parts.length > 1 ? parts.last : '';
    final buffer = StringBuffer();
    if (first.isNotEmpty) buffer.write(first.substring(0, 1).toUpperCase());
    if (last.isNotEmpty && last != first) {
      buffer.write(last.substring(0, 1).toUpperCase());
    }
    return buffer.isEmpty ? '?' : buffer.toString();
  }
}

class PostCommentModel {
  final String id;
  final String postId;
  final String userId;
  final String? parentCommentId;
  final String comment;
  final DateTime creationDate;
  final PostCommentAuthor user;

  const PostCommentModel({
    required this.id,
    required this.postId,
    required this.userId,
    required this.parentCommentId,
    required this.comment,
    required this.creationDate,
    required this.user,
  });

  factory PostCommentModel.fromJson(Map<String, dynamic> json) {
    return PostCommentModel(
      id: (json['id'] as String?) ?? '',
      postId: (json['postId'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      parentCommentId: json['parentCommentId'] as String?,
      comment: (json['comment'] as String?) ?? '',
      creationDate: DateTime.tryParse((json['creationDate'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      user: PostCommentAuthor.fromJson(
        (json['user'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }
}

class CommentThread {
  final PostCommentModel root;
  final List<PostCommentModel> replies;

  const CommentThread({required this.root, required this.replies});
}

List<CommentThread> groupComments(List<PostCommentModel> comments) {
  final byId = <String, PostCommentModel>{
    for (final comment in comments) comment.id: comment,
  };

  String? resolveRootId(PostCommentModel comment) {
    final visited = <String>{comment.id};
    var parentId = comment.parentCommentId;
    while (parentId != null && byId.containsKey(parentId)) {
      if (!visited.add(parentId)) return null;
      final parent = byId[parentId]!;
      if (parent.parentCommentId == null) return parent.id;
      parentId = parent.parentCommentId;
    }
    return null;
  }

  final rootIds = <String>{
    for (final comment in comments)
      if (resolveRootId(comment) == null) comment.id,
  };

  final roots = comments
      .where((comment) => rootIds.contains(comment.id))
      .toList()
    ..sort((a, b) => b.creationDate.compareTo(a.creationDate));

  final repliesByRoot = <String, List<PostCommentModel>>{};
  for (final comment in comments) {
    if (rootIds.contains(comment.id)) continue;
    var rootId = resolveRootId(comment);
    while (rootId != null && !rootIds.contains(rootId)) {
      rootId = byId[rootId]?.parentCommentId;
    }
    if (rootId == null || !rootIds.contains(rootId)) continue;
    repliesByRoot.putIfAbsent(rootId, () => []).add(comment);
  }

  for (final replies in repliesByRoot.values) {
    replies.sort((a, b) => a.creationDate.compareTo(b.creationDate));
  }

  return roots
      .map(
        (root) => CommentThread(
          root: root,
          replies: repliesByRoot[root.id] ?? const [],
        ),
      )
      .toList();
}
