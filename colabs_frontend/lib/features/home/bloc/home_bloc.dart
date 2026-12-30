import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/home_repository.dart';
import '../models/post_model.dart';
import 'home_event.dart';
import 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  final HomeRepository _homeRepository;

  /// Posts con toggle de like en curso — evita doble tap mientras responde el API
  final Set<String> _pendingLikeToggles = {};
  final Map<String, double?> _ratingCache = {};
  final Set<String> _pendingRatingIds = {};
  final List<String> _ratingQueue = [];
  int _activeRatingLoads = 0;
  static const int _maxConcurrentRatings = 3;

  HomeBloc({required HomeRepository homeRepository})
      : _homeRepository = homeRepository,
        super(HomeInitial()) {
    on<FeedLoadRequested>(_onFeedLoadRequested);
    on<FeedLoadMoreRequested>(_onFeedLoadMoreRequested);
    on<FeedRefreshRequested>(_onFeedRefreshRequested);
    on<PostLikeToggled>(_onPostLikeToggled);
    on<HomePostCommentsCountUpdated>(_onPostCommentsCountUpdated);
    on<HomeRatingsRequested>(_onRatingsRequested);
    on<HomeRatingLoaded>(_onRatingLoaded);
  }

  /// Carga inicial del feed
  Future<void> _onFeedLoadRequested(
    FeedLoadRequested event,
    Emitter<HomeState> emit,
  ) async {
    emit(HomeLoading());
    try {
      final response = await _homeRepository.getFeed(page: 1);
      emit(HomeSuccess(
        posts: _applyRatings(response.data),
        hasMore: response.page < response.lastPage,
        currentPage: response.page,
      ));
      add(HomeRatingsRequested(
        profileColabIds: _collectProfileIds(response.data),
      ));
    } catch (e) {
      emit(const HomeError(message: 'Error al cargar el feed'));
    }
  }

  /// Carga más posts — infinite scroll
  Future<void> _onFeedLoadMoreRequested(
    FeedLoadMoreRequested event,
    Emitter<HomeState> emit,
  ) async {
    final current = state;
    if (current is! HomeSuccess || !current.hasMore || current is HomeLoadingMore) return;

    emit(HomeLoadingMore(
      posts: current.posts,
      hasMore: current.hasMore,
      currentPage: current.currentPage,
    ));

    try {
      final nextPage = current.currentPage + 1;
      final response = await _homeRepository.getFeed(page: nextPage);
      emit(HomeSuccess(
        posts: [...current.posts, ..._applyRatings(response.data)],
        hasMore: response.page < response.lastPage,
        currentPage: response.page,
      ));
      add(HomeRatingsRequested(
        profileColabIds: _collectProfileIds(response.data),
      ));
    } catch (e) {
      emit(HomeSuccess(
        posts: current.posts,
        hasMore: current.hasMore,
        currentPage: current.currentPage,
      ));
    }
  }

  /// Refresh silencioso — re-obtiene las páginas ya cargadas sin spinner
  Future<void> _onFeedRefreshRequested(
    FeedRefreshRequested event,
    Emitter<HomeState> emit,
  ) async {
    final current = state;
    if (current is! HomeSuccess || current.posts.isEmpty) return;

    try {
      // Paralelo preservando el orden de páginas
      final responses = await Future.wait(
        List<int>.generate(
          current.currentPage,
          (i) => i + 1,
        ).map((p) => _homeRepository.getFeed(page: p)),
      );

      final posts = responses.expand((r) => r.data).toList();
      emit(HomeSuccess(
        posts: _applyRatings(posts),
        hasMore: responses.last.page < responses.last.lastPage,
        currentPage: responses.last.page,
      ));
      add(HomeRatingsRequested(
        profileColabIds: _collectProfileIds(posts),
        invalidateCache: true,
      ));
    } catch (e) {
      // Silencioso — ante fallo real se mantiene el estado actual
    }
  }

  /// Toggle optimista — actualiza el corazón al instante y revierte si falla
  Future<void> _onPostLikeToggled(
    PostLikeToggled event,
    Emitter<HomeState> emit,
  ) async {
    final current = state;
    if (current is! HomeSuccess) return;
    if (_pendingLikeToggles.contains(event.postId)) return;

    final index = current.posts.indexWhere((p) => p.id == event.postId);
    if (index == -1) return;

    final target = current.posts[index];
    final wasLiked = target.isLiked;

    // Actualización optimista del post afectado
    final newPosts = List<PostModel>.from(current.posts);
    newPosts[index] = target.copyWith(
      isLiked: !wasLiked,
      likesCount: wasLiked ? target.likesCount - 1 : target.likesCount + 1,
    );

    emit(HomeSuccess(
      posts: newPosts,
      hasMore: current.hasMore,
      currentPage: current.currentPage,
    ));

    _pendingLikeToggles.add(event.postId);
    try {
      if (wasLiked) {
        await _homeRepository.unlikePost(event.postId);
      } else {
        await _homeRepository.likePost(event.postId);
      }
    } catch (e) {
      // Revierte el toggle optimista
      emit(HomeSuccess(
        posts: current.posts,
        hasMore: current.hasMore,
        currentPage: current.currentPage,
      ));
    } finally {
      _pendingLikeToggles.remove(event.postId);
    }
  }

  void _onPostCommentsCountUpdated(
    HomePostCommentsCountUpdated event,
    Emitter<HomeState> emit,
  ) {
    final current = state;
    if (current is! HomeSuccess) return;

    final index = current.posts.indexWhere((p) => p.id == event.postId);
    if (index == -1) return;

    final newPosts = List<PostModel>.from(current.posts);
    newPosts[index] = newPosts[index].copyWith(
      commentsCount: event.commentsCount,
    );
    emit(current.copyWith(posts: newPosts));
  }

  void _onRatingsRequested(
    HomeRatingsRequested event,
    Emitter<HomeState> emit,
  ) {
    final ids = event.profileColabIds.where((id) => id.isNotEmpty).toSet();
    if (ids.isEmpty) return;

    final current = state;
    if (event.invalidateCache) {
      // Revalida una sola vez por colaborador visible en esta recarga.
      for (final id in ids) {
        _ratingCache.remove(id);
      }
    }

    for (final id in ids) {
      final isCached = _ratingCache.containsKey(id);
      final isPending = _pendingRatingIds.contains(id);
      final isQueued = _ratingQueue.contains(id);
      if ((isCached && !event.invalidateCache) || isPending || isQueued) continue;
      _ratingQueue.add(id);
    }

    if (event.invalidateCache && current is HomeSuccess) {
      emit(current.copyWith(posts: _applyRatings(current.posts)));
    }

    _drainRatingQueue();
  }

  Future<void> _onRatingLoaded(
    HomeRatingLoaded event,
    Emitter<HomeState> emit,
  ) async {
    _ratingCache[event.profileColabId] = event.averageRating;
    _pendingRatingIds.remove(event.profileColabId);
    if (_activeRatingLoads > 0) _activeRatingLoads--;

    final current = state;
    if (current is HomeSuccess) {
      final updated = current.posts.map((post) {
        if (post.profileColabId != event.profileColabId) return post;
        return post.copyWith(averageRating: event.averageRating);
      }).toList();
      emit(current.copyWith(posts: updated));
    }

    _drainRatingQueue();
  }

  void _drainRatingQueue() {
    while (_activeRatingLoads < _maxConcurrentRatings && _ratingQueue.isNotEmpty) {
      final profileColabId = _ratingQueue.removeAt(0);
      if (_ratingCache.containsKey(profileColabId) ||
          _pendingRatingIds.contains(profileColabId)) {
        continue;
      }
      _pendingRatingIds.add(profileColabId);
      _activeRatingLoads++;
      _fetchRating(profileColabId);
    }
  }

  Future<void> _fetchRating(String profileColabId) async {
    try {
      final average = await _homeRepository.getColabAverageRating(profileColabId);
      if (!isClosed) {
        add(HomeRatingLoaded(profileColabId: profileColabId, averageRating: average));
      }
    } catch (_) {
      if (!isClosed) {
        add(HomeRatingLoaded(profileColabId: profileColabId, averageRating: null));
      }
    }
  }

  List<String> _collectProfileIds(List<PostModel> posts) {
    return posts
        .map((post) => post.profileColabId)
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
  }

  List<PostModel> _applyRatings(List<PostModel> posts) {
    return posts.map((post) {
      if (!_ratingCache.containsKey(post.profileColabId)) return post;
      return post.copyWith(averageRating: _ratingCache[post.profileColabId]);
    }).toList();
  }
}
