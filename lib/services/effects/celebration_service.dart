import 'dart:async';

enum CelebrationType {
  personalRecord, // Zlaté ohňostroje
  challengeClaim, // Barevné konfety
  streakMilestone, // Modro-stříbrné jiskry
}

class CelebrationService {
  CelebrationService._();
  static final CelebrationService instance = CelebrationService._();

  final _celebrationStreamController =
      StreamController<CelebrationType>.broadcast();
  Stream<CelebrationType> get celebrationStream =>
      _celebrationStreamController.stream;

  void trigger(CelebrationType type) {
    _celebrationStreamController.add(type);
  }
}
