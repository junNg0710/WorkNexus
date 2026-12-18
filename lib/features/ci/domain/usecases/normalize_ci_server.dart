import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../entities/ci_server.dart';

/// Tidies what was typed into the CI server form: a web address with its
/// scheme (https when none is given), without a trailing slash or the
/// `/api/v1` the API sits under; the key without spaces around it.
class NormalizeCiServer {
  const NormalizeCiServer();

  Result<CiServer> call({required String baseUrl, required String apiKey}) {
    var url = baseUrl.trim();
    if (url.isEmpty) return const Err(ValidationFailure('No address'));
    if (!url.contains('://')) url = 'https://$url';
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return const Err(ValidationFailure('Not a web address'));
    }
    var path = uri.path.replaceAll(RegExp(r'/+$'), '');
    if (path.endsWith('/api/v1')) {
      path = path.substring(0, path.length - '/api/v1'.length);
    }
    return Ok(CiServer(baseUrl: '${uri.origin}$path', apiKey: apiKey.trim()));
  }
}
