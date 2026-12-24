import 'package:freezed_annotation/freezed_annotation.dart';

part 'ci_server.freezed.dart';

/// The CI server whose job links get a card in chat. [baseUrl] is its web
/// address (`https://ci.example.com`), the API under it at `/api/v1`. The
/// [apiKey] is needed only to start, cancel or retry a job: reading one
/// needs none.
@freezed
abstract class CiServer with _$CiServer {
  const factory CiServer({
    required String baseUrl,
    @Default('') String apiKey,
  }) = _CiServer;
}
