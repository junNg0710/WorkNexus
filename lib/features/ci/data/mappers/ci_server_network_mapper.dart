import '../../domain/value_objects/ci_server_network.dart';

/// The server's status (`GET /api/v1/status`) → [CiServerNetwork]; what is
/// missing or blank is null.
abstract final class CiServerNetworkMapper {
  static CiServerNetwork fromJson(Map<String, dynamic> json) => (
    landingUrl: _str(json['landing_url']),
    lanAddress: _str(json['lan_address']),
  );

  static String? _str(Object? v) =>
      v is String && v.trim().isNotEmpty ? v.trim() : null;
}
