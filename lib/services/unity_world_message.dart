import 'dart:convert';

enum UnityWorldZone { stadium, lab, shop, museum, unknown }

class UnityWorldCommand {
  const UnityWorldCommand({
    required this.type,
    required this.raw,
    this.zone = UnityWorldZone.unknown,
    this.payload = const <String, dynamic>{},
  });

  final String type;
  final String raw;
  final UnityWorldZone zone;
  final Map<String, dynamic> payload;

  bool get isKnown => type.isNotEmpty && type != 'unknown';
}

UnityWorldCommand parseUnityWorldCommand(dynamic rawMessage) {
  final raw = rawMessage is String
      ? rawMessage
      : rawMessage is Map
      ? jsonEncode(rawMessage)
      : rawMessage.toString();

  final decoded = _tryDecode(raw);
  if (decoded is Map<String, dynamic>) {
    final type = (decoded['type'] as String? ?? '').trim();
    final zone = _parseZone(decoded['zone'] as String?);
    return UnityWorldCommand(
      type: type.isEmpty ? 'unknown' : type,
      raw: raw,
      zone: zone,
      payload: decoded,
    );
  }

  return UnityWorldCommand(type: raw.trim(), raw: raw);
}

dynamic _tryDecode(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return null;
  }
}

UnityWorldZone _parseZone(String? rawZone) {
  switch ((rawZone ?? '').trim().toLowerCase()) {
    case 'stadium':
      return UnityWorldZone.stadium;
    case 'lab':
    case 'laboratory':
      return UnityWorldZone.lab;
    case 'shop':
      return UnityWorldZone.shop;
    case 'museum':
      return UnityWorldZone.museum;
    default:
      return UnityWorldZone.unknown;
  }
}
