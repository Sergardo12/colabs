class PostAuthor {
  final String id;
  final String name;
  final String lastName;
  final String? imageProfile;

  const PostAuthor({
    required this.id,
    required this.name,
    required this.lastName,
    this.imageProfile,
  });

  factory PostAuthor.fromJson(Map<String, dynamic> json) {
    return PostAuthor(
      id: json['id'] as String,
      name: json['name'] as String,
      lastName: json['lastName'] as String,
      imageProfile: json['imageProfile'] as String?,
    );
  }
}

class PostOccupation {
  final String id;
  final String name;
  final String? image;

  const PostOccupation({required this.id, required this.name, this.image});

  factory PostOccupation.fromJson(Map<String, dynamic> json) {
    return PostOccupation(
      id: json['id'] as String,
      name: json['name'] as String,
      image: json['image'] as String?,
    );
  }
}

class PostModel {
  final String id;
  final String profileColabId;
  final String description;
  final String? price;
  final List<String> media;
  final int likesCount;
  final int commentsCount;
  final bool isLiked;
  final String createdAt;
  final PostAuthor author;
  final PostOccupation occupation;
  final bool isVerified;
  final double? averageRating;

  const PostModel({
    required this.id,
    required this.profileColabId,
    required this.description,
    required this.price,
    required this.media,
    required this.likesCount,
    required this.commentsCount,
    required this.isLiked,
    required this.createdAt,
    required this.author,
    required this.occupation,
    this.isVerified = false,
    this.averageRating,
  });

  factory PostModel.fromJson(Map<String, dynamic> json) {
    final profileColab = json['profileColab'] as Map<String, dynamic>;
    final user = profileColab['user'] as Map<String, dynamic>;
    final occupations =
        (profileColab['occupations'] as List<dynamic>? ?? const []);

    final rawPrice = json['price'];
    final price = rawPrice == null ? null : rawPrice.toString();

    return PostModel(
      id: json['id'] as String,
      profileColabId: profileColab['id'] as String,
      description: json['description'] as String,
      price: (price == null || price.isEmpty) ? null : price,
      media: (json['media'] as List<dynamic>? ?? const []).cast<String>(),
      likesCount: (json['likesCount'] as num?)?.toInt() ?? 0,
      commentsCount: (json['commentsCount'] as num?)?.toInt() ?? 0,
      isLiked: json['isLiked'] as bool? ?? false,
      createdAt: json['createdAt'] as String,
      author: PostAuthor.fromJson(user),
      occupation: occupations.isNotEmpty
          ? PostOccupation.fromJson(occupations.first as Map<String, dynamic>)
          : const PostOccupation(id: '', name: 'Sin ocupación'),
      isVerified: profileColab['verificationStatus'] == 'verified',
      averageRating: _parseRating(profileColab['averageRating']),
    );
  }

  /// Usado cuando el post viene embebido en una conversación
  /// No tiene profileColab, likesCount, commentsCount ni isLiked
  factory PostModel.fromConversationJson(Map<String, dynamic> json) {
    final rawPrice = json['price'];
    final price = rawPrice == null ? null : rawPrice.toString();
    return PostModel(
      id: json['id'] as String,
      profileColabId: '',
      description: (json['description'] as String?) ?? '',
      price: (price == null || price.isEmpty) ? null : price,
      media: json['media'] != null
          ? (json['media'] as List<dynamic>).cast<String>()
          : const [],
      likesCount: 0,
      commentsCount: 0,
      isLiked: false,
      createdAt: (json['createdAt'] as String?) ?? '',
      author: const PostAuthor(id: '', name: '', lastName: ''),
      occupation: const PostOccupation(id: '', name: ''),
    );
  }

  PostModel copyWith({
    String? id,
    String? profileColabId,
    String? description,
    Object? price = _sentinel,
    List<String>? media,
    int? likesCount,
    int? commentsCount,
    bool? isLiked,
    String? createdAt,
    PostAuthor? author,
    PostOccupation? occupation,
    bool? isVerified,
    Object? averageRating = _sentinel,
  }) {
    return PostModel(
      id: id ?? this.id,
      profileColabId: profileColabId ?? this.profileColabId,
      description: description ?? this.description,
      price: identical(price, _sentinel) ? this.price : price as String?,
      media: media ?? this.media,
      likesCount: likesCount ?? this.likesCount,
      commentsCount: commentsCount ?? this.commentsCount,
      isLiked: isLiked ?? this.isLiked,
      createdAt: createdAt ?? this.createdAt,
      author: author ?? this.author,
      occupation: occupation ?? this.occupation,
      isVerified: isVerified ?? this.isVerified,
      averageRating: identical(averageRating, _sentinel)
          ? this.averageRating
          : averageRating as double?,
    );
  }

  static double? _parseRating(dynamic value) {
    if (value == null) return null;
    final parsed = value is num ? value.toDouble() : double.tryParse('$value');
    if (parsed == null || parsed <= 0) return null;
    return parsed;
  }

  static const Object _sentinel = Object();
}

class PostsResponse {
  final List<PostModel> data;
  final int total;
  final int page;
  final int lastPage;

  const PostsResponse({
    required this.data,
    required this.total,
    required this.page,
    required this.lastPage,
  });

  factory PostsResponse.fromJson(Map<String, dynamic> json) {
    return PostsResponse(
      data: (json['data'] as List<dynamic>)
          .map((e) => PostModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: json['total'] as int,
      page: json['page'] as int,
      lastPage: json['lastPage'] as int,
    );
  }
}
