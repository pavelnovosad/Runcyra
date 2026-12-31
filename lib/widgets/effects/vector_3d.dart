import 'dart:math' as math;
import 'dart:ui' show Offset;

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

/// Shared perspective projector supporting both Y-down (standard Canvas) and
/// Y-up (biomechanical world-space) coordinate conventions.
class Spatial3DProjector {
  const Spatial3DProjector({
    required this.pitch,
    required this.yaw,
    required this.zoom,
    required this.center,
    this.focalLength = 420.0,
    this.cameraDistance = 6.0,
    this.yUp = false,
    this.yawSign = 1.0,
    this.minDepth = 0.25,
  });

  final double pitch;
  final double yaw;
  final double zoom;
  final Offset center;
  final double focalLength;
  final double cameraDistance;
  final bool yUp;
  final double yawSign;
  final double minDepth;

  /// Projects a 3D point into 2D screen coordinates plus perspective scale/depth.
  ({Offset offset, double depth, double scale}) projectWithDepth(
    Vector3D point,
  ) {
    final rotated = point.rotateY(yaw * yawSign).rotateX(pitch);
    final z = (cameraDistance + rotated.z).clamp(minDepth, double.infinity);
    final scale = (focalLength * zoom) / z;
    final dy = yUp ? -rotated.y * scale : rotated.y * scale;
    return (
      offset: Offset(center.dx + rotated.x * scale, center.dy + dy),
      depth: z,
      scale: scale,
    );
  }

  /// Projects a 3D point directly to a 2D [Offset].
  Offset project(Vector3D point) => projectWithDepth(point).offset;

  /// Returns a zero-allocation `(x, y, z)` projector with precomputed frame
  /// trigonometry for hot-loop painters.
  Offset Function(double x, double y, double z) buildFastProjector({
    bool fallbackToCenterOnNearPlane = false,
  }) {
    final effYaw = yaw * yawSign;
    final cosY = math.cos(effYaw);
    final sinY = math.sin(effYaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    final scaledFocal = focalLength * zoom;
    final cx = center.dx;
    final cy = center.dy;
    final dist = cameraDistance;
    final minZ = minDepth;
    final flipY = yUp;
    return (double x, double y, double z) {
      final rx = x * cosY + z * sinY;
      final rz = -x * sinY + z * cosY;
      final ry = y * cosP - rz * sinP;
      final finalZ = y * sinP + rz * cosP;
      final zDist = dist + finalZ;
      if (fallbackToCenterOnNearPlane && zDist <= minZ) {
        return center;
      }
      final clampedZ = zDist > minZ ? zDist : minZ;
      final factor = scaledFocal / clampedZ;
      return Offset(
        cx + rx * factor,
        flipY ? cy - ry * factor : cy + ry * factor,
      );
    };
  }

  /// Projects a Z-up floor-plane 3D point (yaw around Z, pitch around X, Z up).
  Offset projectZUp(Vector3D point) {
    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);

    final rx = point.x * cosY - point.y * sinY;
    final ry = point.x * sinY + point.y * cosY;

    final rz = ry * sinP + point.z * cosP;
    final camY = ry * cosP - point.z * sinP;

    final zTotal = cameraDistance - camY;
    final scale =
        (focalLength / (zTotal <= minDepth ? minDepth : zTotal)) * zoom;
    return Offset(center.dx + rx * scale, center.dy - rz * scale);
  }

  /// Projects a Y-up point with pitch applied before yaw and zoom-scaled depth.
  ({Offset offset, double depth, double scale}) projectPitchFirst(
    Vector3D point, {
    double maxDepth = 3000.0,
  }) {
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);
    final y1 = point.y * cosP - point.z * sinP;
    final z1 = point.y * sinP + point.z * cosP;

    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final x2 = point.x * cosY + z1 * sinY;
    final z2 = -point.x * sinY + z1 * cosY;

    final dist = (cameraDistance - z2 * zoom).clamp(minDepth, maxDepth);
    final scale = (focalLength / dist) * zoom;
    return (
      offset: Offset(center.dx + x2 * scale, center.dy - y1 * scale),
      depth: z2,
      scale: scale,
    );
  }
}
