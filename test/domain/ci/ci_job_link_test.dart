import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_link.dart';
import 'package:work_nexus/core/domain/value_objects/ci_job_state.dart';
import 'package:work_nexus/features/ci/domain/entities/ci_server.dart';
import 'package:work_nexus/features/ci/domain/usecases/match_ci_server.dart';
import 'package:work_nexus/features/ci/domain/usecases/normalize_ci_server.dart';

void main() {
  group('parseCiJobLink', () {
    test('a job, with or without a page of it after the id', () {
      for (final url in [
        'https://ci.example.com/#/jobs/j-472',
        'https://ci.example.com/#/jobs/j-472/artifacts',
        'https://CI.example.com:8443/#/jobs/j-472?tab=log',
      ]) {
        final link = parseCiJobLink(url);
        expect(link?.id, 'j-472', reason: url);
        expect(link?.host, 'ci.example.com', reason: url);
      }
      expect(
        parseCiJobLink('https://ci.example.com:8443/#/jobs/j-1')?.origin,
        'https://ci.example.com:8443',
      );
    });

    test('not the web app\'s own pages, nor odd ids or other links', () {
      for (final url in [
        'https://ci.example.com/#/jobs/actions',
        'https://ci.example.com/#/jobs/',
        'https://ci.example.com/#/builds/actions',
        'https://ci.example.com/jobs/j-472',
        'https://ci.example.com/#/jobs/j 472',
        'https://ci.example.com/#/jobs/..%2F..',
        'ftp://ci.example.com/#/jobs/j-472',
        'https://ci.example.com/#jobs/j-472',
      ]) {
        expect(parseCiJobLink(url), isNull, reason: url);
      }
    });

    test('its pages, at the address the link came from', () {
      final link = parseCiJobLink('https://ci.example.com/#/jobs/j-9/log');
      expect(link, isNotNull);
      if (link == null) return;
      expect(ciJobWebUrl(link), 'https://ci.example.com/#/jobs/j-9');
      expect(
        ciJobWebUrl(link, page: 'artifacts'),
        'https://ci.example.com/#/jobs/j-9/artifacts',
      );
    });
  });

  test('a state the server does not name yet waits', () {
    expect(CiJobState.parse('succeeded'), CiJobState.succeeded);
    expect(CiJobState.parse('Canceled'), CiJobState.cancelled);
    expect(CiJobState.parse('pending'), CiJobState.queued);
    expect(CiJobState.parse(null), CiJobState.queued);
    expect(CiJobState.running.active, isTrue);
    expect(CiJobState.failed.active, isFalse);
  });

  test('a link matches the server on the same host, any scheme or port', () {
    const server = CiServer(baseUrl: 'https://ci.example.com');
    final same = parseCiJobLink('http://ci.example.com:8080/#/jobs/j-1');
    final other = parseCiJobLink('https://ci.other.test/#/jobs/j-1');
    expect(same, isNotNull);
    expect(other, isNotNull);
    if (same == null || other == null) return;
    expect(const MatchCiServer()(server, same), isTrue);
    expect(const MatchCiServer()(server, other), isFalse);
  });

  group('NormalizeCiServer', () {
    const normalize = NormalizeCiServer();

    test('tidies what was typed', () {
      final server = normalize(
        baseUrl: ' ci.example.com/api/v1/ ',
        apiKey: ' key ',
      ).valueOrNull;
      expect(server?.baseUrl, 'https://ci.example.com');
      expect(server?.apiKey, 'key');
      expect(
        normalize(
          baseUrl: 'http://ci.example.com:8080/',
          apiKey: '',
        ).valueOrNull?.baseUrl,
        'http://ci.example.com:8080',
      );
    });

    test('refuses what is no web address', () {
      expect(normalize(baseUrl: '', apiKey: '').isErr, isTrue);
      expect(normalize(baseUrl: 'ftp://x.example', apiKey: '').isErr, isTrue);
    });
  });
}
