import 'package:flutter/material.dart';

enum ReviewQuestionType {
  scale,
  text,
  yesNo;

  String get label {
    switch (this) {
      case ReviewQuestionType.scale:
        return 'Scale';
      case ReviewQuestionType.text:
        return 'Text';
      case ReviewQuestionType.yesNo:
        return 'Yes / No';
    }
  }
}

class ReviewQuestion {
  const ReviewQuestion({
    required this.id,
    required this.prompt,
    required this.type,
  });

  final String id;
  final String prompt;
  final ReviewQuestionType type;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'prompt': prompt,
    'type': type.name,
  };

  factory ReviewQuestion.fromJson(Map<String, dynamic> json) {
    return ReviewQuestion(
      id: json['id'] as String? ?? '',
      prompt: json['prompt'] as String? ?? '',
      type: ReviewQuestionType.values.firstWhere(
        (value) => value.name == json['type'],
        orElse: () => ReviewQuestionType.text,
      ),
    );
  }
}

class ReviewQuestionnaireTemplate {
  const ReviewQuestionnaireTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.questions,
    this.isSystem = false,
  });

  final String id;
  final String title;
  final String description;
  final List<ReviewQuestion> questions;
  final bool isSystem;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'description': description,
    'questions': questions.map((item) => item.toJson()).toList(growable: false),
    'isSystem': isSystem,
  };

  factory ReviewQuestionnaireTemplate.fromJson(Map<String, dynamic> json) {
    return ReviewQuestionnaireTemplate(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      questions: (json['questions'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(ReviewQuestion.fromJson)
          .toList(growable: false),
      isSystem: json['isSystem'] == true,
    );
  }
}

class ReviewQuestionAnswer {
  const ReviewQuestionAnswer({required this.questionId, required this.value});

  final String questionId;
  final String value;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'questionId': questionId,
    'value': value,
  };

  factory ReviewQuestionAnswer.fromJson(Map<String, dynamic> json) {
    return ReviewQuestionAnswer(
      questionId: json['questionId'] as String? ?? '',
      value: json['value'] as String? ?? '',
    );
  }
}

class ReviewSubmission {
  const ReviewSubmission({
    required this.id,
    required this.templateId,
    required this.templateTitle,
    required this.submittedAt,
    required this.answers,
    required this.priorityScore,
    required this.priorityLabel,
    required this.summary,
    this.reviewed = false,
  });

  final String id;
  final String templateId;
  final String templateTitle;
  final DateTime submittedAt;
  final List<ReviewQuestionAnswer> answers;
  final int priorityScore;
  final String priorityLabel;
  final String summary;
  final bool reviewed;

  ReviewSubmission copyWith({bool? reviewed}) {
    return ReviewSubmission(
      id: id,
      templateId: templateId,
      templateTitle: templateTitle,
      submittedAt: submittedAt,
      answers: answers,
      priorityScore: priorityScore,
      priorityLabel: priorityLabel,
      summary: summary,
      reviewed: reviewed ?? this.reviewed,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'templateId': templateId,
    'templateTitle': templateTitle,
    'submittedAt': submittedAt.toIso8601String(),
    'answers': answers.map((item) => item.toJson()).toList(growable: false),
    'priorityScore': priorityScore,
    'priorityLabel': priorityLabel,
    'summary': summary,
    'reviewed': reviewed,
  };

  factory ReviewSubmission.fromJson(Map<String, dynamic> json) {
    return ReviewSubmission(
      id: json['id'] as String? ?? '',
      templateId: json['templateId'] as String? ?? '',
      templateTitle: json['templateTitle'] as String? ?? '',
      submittedAt:
          DateTime.tryParse(json['submittedAt'] as String? ?? '') ??
          DateTime.now(),
      answers: (json['answers'] as List<dynamic>? ?? <dynamic>[])
          .whereType<Map<String, dynamic>>()
          .map(ReviewQuestionAnswer.fromJson)
          .toList(growable: false),
      priorityScore: (json['priorityScore'] as num?)?.toInt() ?? 0,
      priorityLabel: json['priorityLabel'] as String? ?? '',
      summary: json['summary'] as String? ?? '',
      reviewed: json['reviewed'] == true,
    );
  }
}

class ReviewInboxMetric {
  const ReviewInboxMetric({
    required this.label,
    required this.value,
    required this.unit,
    required this.status,
    required this.summary,
    required this.progress,
    required this.accent,
  });

  final String label;
  final String value;
  final String unit;
  final String status;
  final String summary;
  final double progress;
  final Color accent;
}

class ReviewInboxSnapshot {
  const ReviewInboxSnapshot({
    required this.inboxScore,
    required this.inboxLabel,
    required this.inboxSummary,
    required this.metrics,
    required this.templates,
    required this.pendingSubmissions,
    required this.recentlyReviewed,
  });

  final int inboxScore;
  final String inboxLabel;
  final String inboxSummary;
  final List<ReviewInboxMetric> metrics;
  final List<ReviewQuestionnaireTemplate> templates;
  final List<ReviewSubmission> pendingSubmissions;
  final List<ReviewSubmission> recentlyReviewed;
}
