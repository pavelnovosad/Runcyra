import 'package:flutter/material.dart';

/// Category/source tag recorded alongside each in-app transient message.
enum FeedbackSource { system, training, coachCue, split, shop, talent, error }

/// Immutable snapshot of a transient message, coach cue, split banner, or
/// reveal so users can rediscover it at their own pace (WCAG 2.2 SC 2.2.1).
@immutable
class FeedbackHistoryEntry {
  const FeedbackHistoryEntry({
    required this.id,
    required this.message,
    required this.source,
    required this.timestamp,
    this.isError = false,
  });

  final String id;
  final String message;
  final FeedbackSource source;
  final DateTime timestamp;
  final bool isError;
}

/// Session-scoped in-memory ring buffer storing recent transient feedback.
///
/// Entries are intentionally kept only in RAM so sensitive workout, health, or
/// auth notices are never persisted to unencrypted disk storage.
class FeedbackHistoryService extends ChangeNotifier {
  FeedbackHistoryService._();

  static final FeedbackHistoryService instance = FeedbackHistoryService._();

  static const int maxEntries = 100;

  final List<FeedbackHistoryEntry> _entries = <FeedbackHistoryEntry>[];
  int _unreadCount = 0;
  int _nextId = 0;
  String? _lastRecordedMessage;
  DateTime? _lastRecordedAt;

  List<FeedbackHistoryEntry> get entries =>
      List<FeedbackHistoryEntry>.unmodifiable(_entries);

  int get unreadCount => _unreadCount;

  bool get isEmpty => _entries.isEmpty;

  /// Records [message] at the head of the history buffer.
  ///
  /// Consecutive identical messages recorded within 250ms are deduplicated so
  /// calling `CyraSnackBar.show` inside a `CyraScaffoldMessenger` never logs
  /// the same alert twice.
  void record(
    String message, {
    FeedbackSource source = FeedbackSource.system,
    bool isError = false,
    DateTime? timestamp,
  }) {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;

    final now = timestamp ?? DateTime.now();
    if (_lastRecordedMessage == trimmed &&
        _lastRecordedAt != null &&
        now.difference(_lastRecordedAt!).abs() <
            const Duration(milliseconds: 250)) {
      return;
    }

    _lastRecordedMessage = trimmed;
    _lastRecordedAt = now;

    _entries.insert(
      0,
      FeedbackHistoryEntry(
        id: 'fb_${++_nextId}',
        message: trimmed,
        source: isError ? FeedbackSource.error : source,
        timestamp: now,
        isError: isError,
      ),
    );
    if (_entries.length > maxEntries) {
      _entries.removeRange(maxEntries, _entries.length);
    }
    _unreadCount++;
    notifyListeners();
  }

  /// Marks all recorded entries as read (resets the unread badge).
  void markAllRead() {
    if (_unreadCount == 0) return;
    _unreadCount = 0;
    notifyListeners();
  }

  /// Clears every entry from the in-memory history buffer.
  void clear() {
    if (_entries.isEmpty && _unreadCount == 0) return;
    _entries.clear();
    _unreadCount = 0;
    _lastRecordedMessage = null;
    _lastRecordedAt = null;
    notifyListeners();
  }
}

/// Extracts readable text from a [SnackBar.content] widget subtree so raw
/// `ScaffoldMessenger.showSnackBar(SnackBar(...))` calls are captured too.
String extractSnackBarPlainText(Widget widget) {
  final parts = <String>[];

  void visit(Widget node) {
    if (node is Text) {
      final data = node.data;
      if (data != null && data.trim().isNotEmpty) {
        parts.add(data.trim());
      } else if (node.textSpan != null) {
        final spanText = node.textSpan!.toPlainText().trim();
        if (spanText.isNotEmpty) {
          parts.add(spanText);
        }
      }
      return;
    }
    if (node is RichText) {
      final text = node.text.toPlainText().trim();
      if (text.isNotEmpty) parts.add(text);
      return;
    }
    if (node is Flex) {
      for (final child in node.children) {
        visit(child);
      }
      return;
    }
    if (node is SingleChildRenderObjectWidget && node.child != null) {
      visit(node.child!);
      return;
    }
    if (node is ProxyWidget) {
      visit(node.child);
      return;
    }
    if (node is MultiChildRenderObjectWidget) {
      for (final child in node.children) {
        visit(child);
      }
      return;
    }
    if (node is Container && node.child != null) {
      visit(node.child!);
      return;
    }
    if (node is SizedBox && node.child != null) {
      visit(node.child!);
      return;
    }
    if (node is Padding && node.child != null) {
      visit(node.child!);
      return;
    }
    if (node is Align && node.child != null) {
      visit(node.child!);
      return;
    }
    if (node is DefaultTextStyle) {
      visit(node.child);
      return;
    }
  }

  visit(widget);
  return parts.join(' ').trim();
}

/// Drop-in [ScaffoldMessenger] subclass that records every displayed
/// [SnackBar] into [FeedbackHistoryService.instance] before delegating to the
/// framework implementation.
class CyraScaffoldMessenger extends ScaffoldMessenger {
  const CyraScaffoldMessenger({super.key, required super.child});

  @override
  ScaffoldMessengerState createState() => CyraScaffoldMessengerState();
}

class CyraScaffoldMessengerState extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    final text = extractSnackBarPlainText(snackBar.content);
    if (text.isNotEmpty) {
      final bg = snackBar.backgroundColor;
      final looksError = bg != null && bg.r > 0.7 && bg.g < 0.35 && bg.b < 0.35;
      FeedbackHistoryService.instance.record(
        text,
        source: looksError ? FeedbackSource.error : FeedbackSource.system,
        isError: looksError,
      );
    }
    return super.showSnackBar(
      snackBar,
      snackBarAnimationStyle: snackBarAnimationStyle,
    );
  }
}
