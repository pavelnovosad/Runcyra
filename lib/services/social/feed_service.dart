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

String _encodeFeedIsolate(List<FeedActivityEntry> entries) {
  return jsonEncode(entries.map((e) => e.toJson()).toList(growable: false));
}

List<FeedActivityEntry> _decodeFeedIsolate(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  final parsed =
      decoded
          .map(
            (item) => FeedActivityEntry.fromJson(item as Map<String, dynamic>),
          )
          .toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  return parsed.length > FeedService.maxCachedEntries
      ? parsed.sublist(0, FeedService.maxCachedEntries)
      : parsed;
}

class FeedService {
  static const String _cacheKey = 'social_feed_activities_v1';
  static const int maxCachedEntries = 100;

  FeedService._({ApiClient? apiClient}) : _apiClient = apiClient;
  static final FeedService instance = FeedService._();

  final ApiClient? _apiClient;

  ApiClient get _client => _apiClient ?? ApiClient.shared;

  Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  final _feedController = StreamController<List<FeedActivityEntry>>.broadcast();
  Stream<List<FeedActivityEntry>> get feedStream => _feedController.stream;

  int _cacheEpoch = 0;
  List<FeedActivityEntry> _inMemoryCache = [];
  bool _hasLoadedFromStorage = false;

  int get cacheEpoch => _cacheEpoch;

  void clearCache() {
    _cacheEpoch++;
    _inMemoryCache = [];
    _hasLoadedFromStorage = false;
  }

  /// Loads activity feed from local cache without re-emitting on [feedStream]
  /// (so empty feeds never trigger a StreamBuilder/FutureBuilder rebuild loop).
  Future<List<FeedActivityEntry>> getFeed() async {
    if (_hasLoadedFromStorage) {
      return _inMemoryCache;
    }

    final epoch = _cacheEpoch;
    final prefs = await _prefs();
    if (_cacheEpoch != epoch) {
      return const <FeedActivityEntry>[];
    }
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) {
      if (_cacheEpoch != epoch) {
        return const <FeedActivityEntry>[];
      }
      _inMemoryCache = [];
      _hasLoadedFromStorage = true;
      return _inMemoryCache;
    }

    try {
      final parsed = raw.length >= 4096
          ? await compute(_decodeFeedIsolate, raw)
          : _decodeFeedIsolate(raw);
      if (_cacheEpoch != epoch) {
        return const <FeedActivityEntry>[];
      }
      _inMemoryCache = parsed;
      _hasLoadedFromStorage = true;
      return _inMemoryCache;
    } catch (e) {
      debugPrint("[FeedService] Cache parse error: $e");
      if (_cacheEpoch != epoch) {
        return const <FeedActivityEntry>[];
      }
      _inMemoryCache = [];
      _hasLoadedFromStorage = true;
      return _inMemoryCache;
    }
  }

  /// Refreshes feed from multi-user backend when configured, merging unsynced local posts.
  Future<List<FeedActivityEntry>> refreshFromRemote() async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final local = await getFeed();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return const <FeedActivityEntry>[];
    }
    if (!ApiConfig.isBackendConfigured || ApiConfig.isOfflineMode) {
      return local;
    }
    try {
      final response = await _client.get('/api/v1/social/feed');
      if (_cacheEpoch != epoch ||
          AwsBackupService.instance.wipeEpoch != wipeEpoch) {
        return const <FeedActivityEntry>[];
      }
      if (response is List) {
        final localById = {for (final entry in local) entry.id: entry};
        final remoteEntries = response.whereType<Map>().map((m) {
          final map = Map<String, dynamic>.from(m);
          final parsed = FeedActivityEntry.fromJson(
            map,
          ).copyWith(isSyncedRemote: true);
          final localEntry = localById[parsed.id];
          if (localEntry == null) {
            return parsed;
          }
          final mergedComments = parsed.comments.isNotEmpty
              ? parsed.comments
              : localEntry.comments;
          final mergedLikedByUsers = parsed.likedByUsers.isNotEmpty
              ? parsed.likedByUsers
              : (map['likedByMe'] == true ||
                        (localEntry.likedByUsers.isNotEmpty &&
                            parsed.kudosCount >= localEntry.kudosCount)
                    ? localEntry.likedByUsers
                    : const <String>[]);
          return parsed.copyWith(
            comments: mergedComments,
            likedByUsers: mergedLikedByUsers,
          );
        }).toList();
        final remoteIds = remoteEntries.map((e) => e.id).toSet();
        final localOnly = local
            .where((e) => !remoteIds.contains(e.id))
            .toList();
        final merged = [...remoteEntries, ...localOnly]
          ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
        final capped = merged.length > maxCachedEntries
            ? merged.sublist(0, maxCachedEntries)
            : merged;
        if (_cacheEpoch != epoch ||
            AwsBackupService.instance.wipeEpoch != wipeEpoch) {
          return const <FeedActivityEntry>[];
        }
        _inMemoryCache = capped;
        _hasLoadedFromStorage = true;
        await cacheFeed(capped, expectedEpoch: epoch);
        if (_cacheEpoch != epoch ||
            AwsBackupService.instance.wipeEpoch != wipeEpoch) {
          return const <FeedActivityEntry>[];
        }
        return capped;
      }
    } catch (e) {
      debugPrint('[FeedService] Remote refresh skipped: $e');
    }
    return (_cacheEpoch != epoch ||
            AwsBackupService.instance.wipeEpoch != wipeEpoch)
        ? const <FeedActivityEntry>[]
        : local;
  }

  /// Publishes a new activity to the feed (optimistic local + optional remote sync).
  Future<void> publishActivity(FeedActivityEntry entry) async {
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final currentFeed = await getFeed();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final updated = [entry, ...currentFeed];
    final capped = updated.length > maxCachedEntries
        ? updated.sublist(0, maxCachedEntries)
        : updated;
    _inMemoryCache = capped;
    _hasLoadedFromStorage = true;
    await cacheFeed(capped, expectedEpoch: epoch);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }

    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    if (ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode) {
      unawaited(
        _client
            .post('/api/v1/social/feed', body: entry.toJson())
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
    final avgPaceMin = session.averagePaceMinutesPerKm;
    if (avgPaceMin != null && avgPaceMin > 0) {
      final mins = avgPaceMin.floor();
      final secs = ((avgPaceMin - mins) * 60).round().toString().padLeft(
        2,
        '0',
      );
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
    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final currentFeed = await getFeed();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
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

    final nextCount = isLiked
        ? (entry.kudosCount > 0 ? entry.kudosCount - 1 : 0)
        : entry.kudosCount + 1;
    final updatedEntry = entry.copyWith(
      likedByUsers: liked,
      kudosCount: nextCount,
    );

    currentFeed[index] = updatedEntry;
    _inMemoryCache = currentFeed;
    await cacheFeed(currentFeed, expectedEpoch: epoch);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }

    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    if (ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode) {
      unawaited(
        _client
            .post(
              '/api/v1/social/feed/$activityId/kudos',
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

    final epoch = _cacheEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final currentFeed = await getFeed();
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final index = currentFeed.indexWhere((entry) => entry.id == activityId);
    if (index == -1) return;

    final entry = currentFeed[index];
    final comments = List<String>.from(entry.comments);
    comments.add(commentText.trim());

    final updatedEntry = entry.copyWith(comments: comments);
    currentFeed[index] = updatedEntry;
    _inMemoryCache = currentFeed;
    await cacheFeed(currentFeed, expectedEpoch: epoch);
    if (_cacheEpoch != epoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }

    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
    if (ApiConfig.isBackendConfigured && !ApiConfig.isOfflineMode) {
      unawaited(
        _client
            .post(
              '/api/v1/social/feed/$activityId/comments',
              body: {'comment': commentText.trim()},
            )
            .then((_) {})
            .catchError((Object e) {
              debugPrint('[FeedService] Remote comment failed: $e');
            }),
      );
    }
  }

  /// Save activities list to local shared prefs (capped and isolate-encoded for larger feeds).
  Future<void> cacheFeed(
    List<FeedActivityEntry> feed, {
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? _cacheEpoch;
    if (epoch != _cacheEpoch) return;
    final capped = List<FeedActivityEntry>.from(
      feed.length > maxCachedEntries ? feed.sublist(0, maxCachedEntries) : feed,
      growable: false,
    );
    final raw = capped.length >= 10
        ? await compute(_encodeFeedIsolate, capped)
        : _encodeFeedIsolate(capped);
    if (epoch != _cacheEpoch) return;
    final prefs = await _prefs();
    if (epoch != _cacheEpoch) return;
    await prefs.setString(_cacheKey, raw);
    if (epoch != _cacheEpoch) return;
    _inMemoryCache = capped;
    _hasLoadedFromStorage = true;
    _feedController.add(capped);
  }
}
