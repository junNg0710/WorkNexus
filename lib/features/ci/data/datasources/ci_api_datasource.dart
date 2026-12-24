import 'package:dio/dio.dart';

import '../../../../core/tools/ci_jobs.dart';

/// The CI server's REST API (`<base>/api/v1`). Reading needs no key; the
/// key goes only with the requests that change a job.
class CiApiDatasource {
  CiApiDatasource([Dio? dio])
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              // A `.local` server is out of reach away from its network:
              // give up soon rather than hold a card loading.
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 15),
              sendTimeout: const Duration(seconds: 10),
            ),
          );

  final Dio _dio;

  Future<Map<String, dynamic>> job(String base, String id) async {
    final response = await _dio.get<Object?>(
      '$base/api/v1/jobs/${Uri.encodeComponent(id)}',
    );
    final data = response.data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('The job is not a JSON object');
    }
    return data;
  }

  Future<void> command(
    String base,
    String id,
    CiJobCommand command, {
    required String apiKey,
  }) => _dio.post<Object?>(
    '$base/api/v1/jobs/${Uri.encodeComponent(id)}/${command.name}',
    options: Options(headers: {'X-API-Key': apiKey}),
  );

  Future<void> health(String base) => _dio.get<Object?>('$base/api/v1/health');

  /// The server's status: its builders, services and network.
  Future<Map<String, dynamic>> status(String base) async {
    final data = (await _dio.get<Object?>('$base/api/v1/status')).data;
    if (data is! Map<String, dynamic>) {
      throw const FormatException('The status is not a JSON object');
    }
    return data;
  }
}
