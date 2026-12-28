import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/community_command_models.dart';
import '../../models/review_inbox_models.dart';
import '../aws/aws_backup_service.dart';
import '../security/secure_storage_service.dart';

class ReviewInboxService {
  static const String _templatesKey = 'review_templates_v1';
  static const String _submissionsKey = 'review_submissions_v1';
  static const Duration _cacheTtl = Duration(minutes: 5);
  static ReviewInboxSnapshot? _cachedSnapshot;
  static DateTime? _cacheTimestamp;
  static int? _cachedCommunityScore;
  static Future<ReviewInboxSnapshot>? _inFlightBuild;
  static int? _inFlightCommunityScore;
  static int _cacheEpoch = 0;

  static void clearCache() {
    _cacheEpoch++;
    _cachedSnapshot = null;
    _cacheTimestamp = null;
    _cachedCommunityScore = null;
    _inFlightBuild = null;
    _inFlightCommunityScore = null;
  }

  Future<ReviewInboxSnapshot> build({
    required CommunityCommandSnapshot communitySnapshot,
    bool forceRefresh = false,
  }) {
    final score = communitySnapshot.commandScore;
    if (!forceRefresh) {
      if (_cachedSnapshot != null &&
          _cacheTimestamp != null &&
          _cachedCommunityScore == score &&
          DateTime.now().difference(_cacheTimestamp!) < _cacheTtl) {
        return Future.value(_cachedSnapshot!);
      }
      if (_inFlightBuild != null && _inFlightCommunityScore == score) {
        return _inFlightBuild!;
      }
    }

    final epoch = _cacheEpoch;
    final future =
        _computeSnapshot(
          communitySnapshot: communitySnapshot,
          epoch: epoch,
        ).whenComplete(() {
          if (_cacheEpoch == epoch && _inFlightCommunityScore == score) {
            _inFlightBuild = null;
            _inFlightCommunityScore = null;
          }
        });
    _inFlightBuild = future;
    _inFlightCommunityScore = score;
    return future;
  }

  Future<ReviewInboxSnapshot> _computeSnapshot({
    required CommunityCommandSnapshot communitySnapshot,
    required int epoch,
  }) async {
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final results = await Future.wait([getTemplates(), _loadSubmissions()]);
    final templates = results[0] as List<ReviewQuestionnaireTemplate>;
    final submissions = results[1] as List<ReviewSubmission>;
    final pending =
        submissions.where((item) => !item.reviewed).toList(growable: false)
          ..sort((a, b) => b.priorityScore.compareTo(a.priorityScore));
    final reviewed =
        submissions.where((item) => item.reviewed).toList(growable: false)
          ..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

    final responseReadiness = templates.isEmpty
        ? 0
        : (submissions.length.clamp(0, templates.length) /
                  templates.length *
                  100)
              .round()
              .clamp(0, 100);
    final queueHealth = pending.isEmpty
        ? 92
        : (100 - (pending.length.clamp(0, 6) / 6 * 100)).round().clamp(0, 100);
    final actionSignal = pending.isEmpty ? 84 : pending.first.priorityScore;
    final communitySupport = communitySnapshot.commandScore;

    final inboxScore =
        ((responseReadiness * 0.24) +
                (queueHealth * 0.28) +
                (actionSignal * 0.24) +
                (communitySupport * 0.24))
            .round()
            .clamp(0, 100);

    final metrics = <ReviewInboxMetric>[
      ReviewInboxMetric(
        label: 'Response readiness',
        value: '$responseReadiness',
        unit: '/100',
        status: responseReadiness >= 80
            ? 'Covered'
            : responseReadiness >= 60
            ? 'Buildable'
            : 'Thin',
        summary:
            'Shows whether the review system has enough fresh answers to steer decisions instead of guessing.',
        progress: responseReadiness / 100,
        accent: const Color(0xFF38BDF8),
      ),
      ReviewInboxMetric(
        label: 'Queue health',
        value: '$queueHealth',
        unit: '/100',
        status: queueHealth >= 80
            ? 'Controlled'
            : queueHealth >= 60
            ? 'Busy'
            : 'Overloaded',
        summary:
            'A review inbox should surface priority cleanly, not collapse into an unreviewed pile.',
        progress: queueHealth / 100,
        accent: const Color(0xFF22C55E),
      ),
      ReviewInboxMetric(
        label: 'Top priority signal',
        value: '$actionSignal',
        unit: '/100',
        status: actionSignal >= 80
            ? 'Act now'
            : actionSignal >= 60
            ? 'Relevant'
            : 'Low pressure',
        summary:
            'Translates questionnaire answers into operational urgency so follow-up becomes obvious.',
        progress: actionSignal / 100,
        accent: const Color(0xFFF97316),
      ),
      ReviewInboxMetric(
        label: 'Community support',
        value: '${communitySnapshot.commandScore}',
        unit: '/100',
        status: communitySnapshot.commandLabel,
        summary:
            'A good review system works even better when social accountability is strong enough to reinforce the plan.',
        progress: communitySnapshot.commandScore / 100,
        accent: const Color(0xFF8B5CF6),
      ),
    ];

    final snapshot = ReviewInboxSnapshot(
      inboxScore: inboxScore,
      inboxLabel: inboxScore >= 80
          ? 'Review System Ready'
          : inboxScore >= 62
          ? 'Review Flow Building'
          : 'Needs Better Intake',
      inboxSummary: pending.isEmpty
          ? 'The inbox is calm and usable. That means questionnaires are feeding decisions without creating clutter.'
          : 'The review system is strongest when it converts answers into a small number of clear follow-ups instead of dumping raw forms into storage.',
      metrics: metrics,
      templates: templates,
      pendingSubmissions: pending.take(6).toList(growable: false),
      recentlyReviewed: reviewed.take(4).toList(growable: false),
    );
    if (_cacheEpoch == epoch &&
        SecureStorageService.instance.clearEpoch == clearEpoch &&
        AwsBackupService.instance.wipeEpoch == wipeEpoch) {
      _cachedSnapshot = snapshot;
      _cacheTimestamp = DateTime.now();
      _cachedCommunityScore = communitySnapshot.commandScore;
    }
    return snapshot;
  }

  Future<List<ReviewQuestionnaireTemplate>> getTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_templatesKey);
    if (raw == null || raw.isEmpty) {
      final defaults = _defaultTemplates();
      await prefs.setString(
        _templatesKey,
        jsonEncode(
          defaults.map((item) => item.toJson()).toList(growable: false),
        ),
      );
      return defaults;
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (item) => ReviewQuestionnaireTemplate.fromJson(
              item as Map<String, dynamic>,
            ),
          )
          .toList(growable: false);
    } catch (_) {
      final defaults = _defaultTemplates();
      await prefs.setString(
        _templatesKey,
        jsonEncode(
          defaults.map((item) => item.toJson()).toList(growable: false),
        ),
      );
      return defaults;
    }
  }

  Future<void> createTemplate(ReviewQuestionnaireTemplate template) async {
    final templates = await getTemplates();
    templates.add(template);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _templatesKey,
      jsonEncode(
        templates.map((item) => item.toJson()).toList(growable: false),
      ),
    );
    clearCache();
    AwsBackupService.instance.scheduleSync();
  }

  Future<void> submitTemplate(
    ReviewQuestionnaireTemplate template,
    List<ReviewQuestionAnswer> answers,
  ) async {
    final epoch = _cacheEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final submissions = List<ReviewSubmission>.from(await _loadSubmissions());
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final submittedAt = DateTime.now();
    final priority = _priorityFromAnswers(answers);
    submissions.insert(
      0,
      ReviewSubmission(
        id: submittedAt.microsecondsSinceEpoch.toString(),
        templateId: template.id,
        templateTitle: template.title,
        submittedAt: submittedAt,
        answers: answers,
        priorityScore: priority,
        priorityLabel: priority >= 80
            ? 'High'
            : priority >= 60
            ? 'Medium'
            : 'Low',
        summary: _summaryFromAnswers(template, answers, priority),
      ),
    );

    final encoded = jsonEncode(
      submissions.map((item) => item.toJson()).toList(growable: false),
    );
    await SecureStorageService.instance.putAndPurgeLegacy(
      _submissionsKey,
      encoded,
      expectedEpoch: clearEpoch,
    );
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    clearCache();
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  Future<void> markReviewed(String submissionId) async {
    final epoch = _cacheEpoch;
    final clearEpoch = SecureStorageService.instance.clearEpoch;
    final wipeEpoch = AwsBackupService.instance.wipeEpoch;
    final submissions = List<ReviewSubmission>.from(await _loadSubmissions());
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    final index = submissions.indexWhere((item) => item.id == submissionId);
    if (index < 0) return;
    submissions[index] = submissions[index].copyWith(reviewed: true);
    final encoded = jsonEncode(
      submissions.map((item) => item.toJson()).toList(growable: false),
    );
    await SecureStorageService.instance.putAndPurgeLegacy(
      _submissionsKey,
      encoded,
      expectedEpoch: clearEpoch,
    );
    if (_cacheEpoch != epoch ||
        SecureStorageService.instance.clearEpoch != clearEpoch ||
        AwsBackupService.instance.wipeEpoch != wipeEpoch) {
      return;
    }
    clearCache();
    AwsBackupService.instance.scheduleSync(expectedWipeEpoch: wipeEpoch);
  }

  Future<List<ReviewSubmission>> _loadSubmissions() async {
    final raw = await SecureStorageService.instance.getStringMigrated(
      _submissionsKey,
    );
    if (raw == null || raw.isEmpty) {
      return <ReviewSubmission>[];
    }
    try {
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map(
            (item) => ReviewSubmission.fromJson(item as Map<String, dynamic>),
          )
          .toList();
    } catch (_) {
      return <ReviewSubmission>[];
    }
  }

  int _priorityFromAnswers(List<ReviewQuestionAnswer> answers) {
    var score = 35;
    for (final answer in answers) {
      final numeric = int.tryParse(answer.value);
      if (numeric != null) {
        score += (5 - numeric).clamp(0, 5) * 8;
      } else if (answer.value.toLowerCase() == 'yes') {
        score += 10;
      } else if (answer.value.trim().length > 30) {
        score += 6;
      }
    }
    return score.clamp(0, 100);
  }

  String _summaryFromAnswers(
    ReviewQuestionnaireTemplate template,
    List<ReviewQuestionAnswer> answers,
    int priority,
  ) {
    if (priority >= 80) {
      return '${template.title} surfaced a high-priority response pattern. The next step should be quick review and a concrete adjustment.';
    }
    if (priority >= 60) {
      return '${template.title} is signaling something worth reviewing soon. The answers are useful enough to shape the next decision.';
    }
    return '${template.title} came back fairly calm. This is more about tracking baseline than urgent intervention right now.';
  }

  List<ReviewQuestionnaireTemplate> _defaultTemplates() {
    return const <ReviewQuestionnaireTemplate>[
      ReviewQuestionnaireTemplate(
        id: 'template_weekly_recovery',
        title: 'Weekly Recovery Review',
        description:
            'Captures recovery quality, fatigue pressure, and confidence before the next training block.',
        isSystem: true,
        questions: <ReviewQuestion>[
          ReviewQuestion(
            id: 'weekly_energy',
            prompt: 'How supported did your energy feel this week?',
            type: ReviewQuestionType.scale,
          ),
          ReviewQuestion(
            id: 'weekly_sleep',
            prompt: 'How consistent was your sleep this week?',
            type: ReviewQuestionType.scale,
          ),
          ReviewQuestion(
            id: 'weekly_notes',
            prompt: 'What created the most friction this week?',
            type: ReviewQuestionType.text,
          ),
        ],
      ),
      ReviewQuestionnaireTemplate(
        id: 'template_training_readiness',
        title: 'Training Readiness Check',
        description:
            'Quick pre-block readiness audit that can trigger adjustments before strain spills over.',
        isSystem: true,
        questions: <ReviewQuestion>[
          ReviewQuestion(
            id: 'readiness_confidence',
            prompt:
                'Do you feel ready for higher-quality work in the next 48 hours?',
            type: ReviewQuestionType.yesNo,
          ),
          ReviewQuestion(
            id: 'soreness_level',
            prompt: 'How heavy does the body feel right now?',
            type: ReviewQuestionType.scale,
          ),
          ReviewQuestion(
            id: 'readiness_notes',
            prompt: 'Anything unusual the plan should respect?',
            type: ReviewQuestionType.text,
          ),
        ],
      ),
      ReviewQuestionnaireTemplate(
        id: 'template_nutrition_followup',
        title: 'Nutrition Follow-up',
        description:
            'Turns meal compliance and stability into a cleaner follow-up loop.',
        isSystem: true,
        questions: <ReviewQuestion>[
          ReviewQuestion(
            id: 'fueling_quality',
            prompt: 'How in-control did fueling feel this week?',
            type: ReviewQuestionType.scale,
          ),
          ReviewQuestion(
            id: 'glucose_swings',
            prompt: 'Did you notice appetite crashes or energy swings?',
            type: ReviewQuestionType.yesNo,
          ),
          ReviewQuestion(
            id: 'nutrition_blocker',
            prompt: 'What made consistency hardest?',
            type: ReviewQuestionType.text,
          ),
        ],
      ),
    ];
  }
}
