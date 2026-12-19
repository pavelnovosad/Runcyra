import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/social/feed_models.dart';
import '../../models/training_session.dart';
import '../api/api_client.dart';
import '../api/api_config.dart';
import '../effects/celebration_service.dart';
import '../aws/aws_backup_service.dart';

class FeedService {
  static const String _cacheKey = 'social_feed_activities_v1';

  FeedService._({ApiClient? apiClient}) : _apiClient = apiClient;
  static final FeedService instance = FeedService._();

  final ApiClient? _apiClient;

  ApiClient get _client => _apiClient ?? ApiClient.shared;

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  final _feedController = StreamController<List<FeedActivityEntry>>.broadcast();
  Stream<List<FeedActivityEntry>> get feedStream => _feedController.stream;

  List<FeedActivityEntry> _inMemoryCache = [];

  /// Loads activity feed from local cache and triggers stream.
  Future<List<FeedActivityEntry>> getFeed() async {
    if (_inMemoryCache.isNotEmpty) {
      return _inMemoryCache;
    }

    final prefs = await _prefs();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) {
      _inMemoryCache = [];
      _feedController.add(_inMemoryCache);
      return _inMemoryCache;
    }

    try {
      final List<dynamic> decoded = jsonDecode(raw);
      _inMemoryCache =
          decoded
              .map(
                (item) =>
                    FeedActivityEntry.fromJson(item as Map<String, dynamic>),
              )
              .toList()
            ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
      _feedController.add(_inMemoryCache);
      return _inMemoryCache;
    } catch (e) {
      debugPrint("[FeedService] Cache parse error: $e");
      _inMemoryCache = [];
      return _inMemoryCache;
    }
  }

  /// Refreshes feed from multi-user backend when configured, merging unsynced local posts.
  Future<List<FeedActivityEntry>> refreshFromRemote() async {
    final local = await getFeed();
    if (!ApiConfig.isBackendConfigured || ApiConfig.isOfflineMode) {
      return local;
    }
    try {
      final response = await _client.get('/api/social/feed');
      if (response is List) {
        final remoteEntries = response
            .whereType<Map>()
            .map(
              (m) => FeedActivityEntry.fromJson(
                Map<String, dynamic>.from(m),
              ).copyWith(isSyncedRemote: true),
            )
            .toList();
        final remoteIds = remoteEntries.map((e) => e.id).toSet();
        final localOnly = local
            .where((e) => !remoteIds.contains(e.id))
            .toList();
        final merged = [...remoteEntries, ...localOnly]
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        _inMemoryCache = merged;
        await cacheFeed(merged);
        return merged;
      }
    } catch (e) {
      debugPrint('[FeedService] Remote refresh skipped: $e');
    }
    return local;
  }

  /// Publishes a new activity to the feed (optimistic local + optional remote sync).
  Future<void> publishActivity(FeedActivityEntry entry) async {
    final currentFeed = await getFeed();
    final updated = [entry, ...currentFeed];
    _inMemoryCache = updated;
    await cacheFeed(updated);

    AwsBackupService.instance.scheduleSync();
    if (ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode) {
      unawaited(
        _client
            .post('/api/social/feed', body: entry.toJson())
            .then((_) {})
            .catchError((Object e) {
              debugPrint('[FeedService] Remote publish failed: $e');
            }),
      );
    }
  }

  /// Publishes a [TrainingSession] with optional contextual highlight badge and tonnage.
  Future<void> publishFromTrainingSession(
    TrainingSession session, {
    required String userId,
    required String userName,
    String? highlightBadge,
    double? tonnageKg,
  }) async {
    String? paceLabel;
    if (session.averagePace != null && session.averagePace! > 0) {
      final mins = session.averagePace!.floor();
      final secs = ((session.averagePace! - mins) * 60)
          .round()
          .toString()
          .padLeft(2, '0');
      paceLabel = '$mins:$secs /km';
    }

    final entry = FeedActivityEntry(
      id: 'feed_${session.id}',
      userId: userId,
      userName: userName,
      title: session.activityTypeLabel ?? session.activityType.displayName,
      activityType: session.activityType.name,
      distanceKm: session.distance,
      duration: session.duration,
      kudosCount: 0,
      comments: const [],
      likedByUsers: const [],
      timestamp: session.dateTime,
      highlightBadge: highlightBadge,
      tonnageKg: tonnageKg,
      averagePaceLabel: paceLabel,
    );
    await publishActivity(entry);
  }

  /// Toggles kudos on an activity, triggering celebration particles if liked by self.
  Future<void> toggleKudos(String activityId, String currentUserId) async {
    final currentFeed = await getFeed();
    final index = currentFeed.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return;

    final entry = currentFeed[index];
    final liked = List<String>.from(entry.likedByUsers);
    final isLiked = liked.contains(currentUserId);

    if (isLiked) {
      liked.remove(currentUserId);
    } else {
      liked.add(currentUserId);
      CelebrationService.instance.trigger(CelebrationType.challengeClaim);
    }

    final updatedEntry = entry.copyWith(
      likedByUsers: liked,
      kudosCount: liked.length,
    );

    currentFeed[index] = updatedEntry;
    _inMemoryCache = currentFeed;
    await cacheFeed(currentFeed);

    AwsBackupService.instance.scheduleSync();
    if (ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode) {
      unawaited(
        _client
            .post(
              '/api/social/feed/$activityId/kudos',
              body: {'userId': currentUserId, 'liked': !isLiked},
            )
            .then((_) {})
            .catchError((Object e) {
              debugPrint('[FeedService] Remote kudos failed: $e');
            }),
      );
    }
  }

  /// Add a text comment to an activity.
  Future<void> addComment(String activityId, String commentText) async {
    if (commentText.trim().isEmpty) return;

    final currentFeed = await getFeed();
    final index = currentFeed.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return;

    final entry = currentFeed[index];
    final comments = List<String>.from(entry.comments);
    comments.add(commentText.trim());

    final updatedEntry = entry.copyWith(comments: comments);
    currentFeed[index] = updatedEntry;
    _inMemoryCache = currentFeed;
    await cacheFeed(currentFeed);

    AwsBackupService.instance.scheduleSync();
    if (ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode) {
      unawaited(
        _client
            .post(
              '/api/social/feed/$activityId/comments',
              body: {'comment': commentText.trim()},
            )
            .then((_) {})
            .catchError((Object e) {
              debugPrint('[FeedService] Remote comment failed: $e');
            }),
      );
    }
  }

  /// Save activities list to local shared prefs.
  Future<void> cacheFeed(List<FeedActivityEntry> feed) async {
    final prefs = await _prefs();
    final raw = jsonEncode(feed.map((e) => e.toJson()).toList());
    await prefs.setString(_cacheKey, raw);
    _feedController.add(feed);
  }
}
