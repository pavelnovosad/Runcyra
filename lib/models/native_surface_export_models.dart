class NativeSurfaceExportStatus {
  const NativeSurfaceExportStatus({
    required this.isAvailable,
    required this.storageMode,
    required this.lastExportedAt,
    required this.exportedSurfaceCount,
    required this.summary,
  });

  final bool isAvailable;
  final String storageMode;
  final DateTime? lastExportedAt;
  final int exportedSurfaceCount;
  final String summary;

  factory NativeSurfaceExportStatus.fromJson(Map<Object?, Object?> json) {
    return NativeSurfaceExportStatus(
      isAvailable: json['isAvailable'] == true,
      storageMode: json['storageMode']?.toString() ?? 'unavailable',
      lastExportedAt: DateTime.tryParse(
        json['lastExportedAt']?.toString() ?? '',
      ),
      exportedSurfaceCount:
          (json['exportedSurfaceCount'] as num?)?.toInt() ?? 0,
      summary: json['summary']?.toString() ?? '',
    );
  }
}
