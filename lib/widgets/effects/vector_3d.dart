import 'dart:math' as math;

/// Simple 3D vector for mathematical spatial calculations.
class Vector3D {
  final double x;
  final double y;
  final double z;

  const Vector3D(this.x, this.y, this.z);

  Vector3D copyWith({double? x, double? y, double? z}) =>
      Vector3D(x ?? this.x, y ?? this.y, z ?? this.z);

  Vector3D rotateX(double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    return Vector3D(x, y * cosA - z * sinA, y * sinA + z * cosA);
  }

  Vector3D rotateY(double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    return Vector3D(x * cosA + z * sinA, y, -x * sinA + z * cosA);
  }

  Vector3D rotateZ(double angle) {
    final double cosA = math.cos(angle);
    final double sinA = math.sin(angle);
    return Vector3D(x * cosA - y * sinA, x * sinA + y * cosA, z);
  }

  Vector3D add(Vector3D other) =>
      Vector3D(x + other.x, y + other.y, z + other.z);

  Vector3D scale(double factor) => Vector3D(x * factor, y * factor, z * factor);
}
