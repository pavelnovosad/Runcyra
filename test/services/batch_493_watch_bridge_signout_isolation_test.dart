import 'package:athletics_app/services/native/watch_connectivity_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Batch 493 WatchConnectivityService.clearUserContextOnSignOut invokes native bridge method',
    () async {
      const channel = MethodChannel('runcyra/watch_connectivity_test_493');
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            return call.method == 'clearUserContextOnSignOut';
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null);
      });

      final service = WatchConnectivityService.createForTesting(channel);
      final ok = await service.clearUserContextOnSignOut();

      expect(ok, isTrue);
      expect(calls, equals(<String>['clearUserContextOnSignOut']));
    },
  );

  test(
    'Batch 516 WatchIncomingCommand parses owner userId and sessionEpoch',
    () {
      final cmd = WatchIncomingCommand.tryFromMap(<Object?, Object?>{
        'command': 'completed_workout',
        'distanceKm': 5.2,
        'durationSeconds': 1560,
        'heartRate': 154,
        'userId': 'user-abc',
        'sessionEpoch': 7,
      });

      expect(cmd, isNotNull);
      expect(cmd!.type, WatchCommandType.completedWorkout);
      expect(cmd.userId, 'user-abc');
      expect(cmd.sessionEpoch, 7);
    },
  );
}
