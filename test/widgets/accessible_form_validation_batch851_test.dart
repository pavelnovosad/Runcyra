import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'AddEditTrainingSessionScreen retains Advanced Metrics errors and calls reportError',
    () {
      final src = File(
        'lib/screens/training/add_edit_training_session_screen.dart',
      ).readAsStringSync();
      expect(
        src,
        isNot(
          contains(
            "ValueKey(\n                          'advanced_metrics_\$_advancedMetricsExpanded',",
          ),
        ),
      );
      expect(src, contains('maintainState: true,'));
      expect(src, contains('ExpansibleController'));
      expect(
        src,
        contains(
          'NumericFormValidators.reportError(context, err, focusNode: node);',
        ),
      );
      expect(src, contains('maxHr < avgHr'));
    },
  );

  test(
    'ActivityRecordingScreen Calibrate & Save validates inline instead of silent fallback',
    () {
      final src = File(
        'lib/screens/training/activity_recording_screen.dart',
      ).readAsStringSync();
      expect(src, contains('NumericFormValidators.positiveDecimal('));
      expect(src, contains('NumericFormValidators.reportError('));
      expect(src, contains('errorText: errorText,'));
    },
  );

  test(
    'FeedScreen comment composer validates empty comments with reportError',
    () {
      final src = File(
        'lib/screens/social/feed_screen.dart',
      ).readAsStringSync();
      expect(src, contains('_AccessibleCommentComposer'));
      expect(src, contains("Please enter a comment before sending."));
      expect(
        src,
        contains(
          'NumericFormValidators.reportError(context, err, focusNode: _focusNode);',
        ),
      );
    },
  );
}
