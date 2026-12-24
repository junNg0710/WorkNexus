import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;

import '../../../../app/di/service_locator.dart';
import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../domain/entities/ci_server.dart';
import '../../domain/repositories/ci_job_repository.dart';
import '../../domain/repositories/ci_server_repository.dart';
import '../../domain/usecases/find_ci_lan_origin.dart';
import '../../domain/usecases/match_ci_server.dart';
import '../../domain/usecases/normalize_ci_server.dart';

final ciServerRepositoryProvider = Provider<CiServerRepository>(
  (ref) => getIt<CiServerRepository>(),
);

final ciJobRepositoryProvider = Provider<CiJobRepository>(
  (ref) => getIt<CiJobRepository>(),
);

/// The CI server set up in Settings; null when there is none (or it could
/// not be read). Kept: every job card asks for it.
final ciServerProvider = FutureProvider<CiServer?>(
  (ref) async =>
      (await ref.watch(ciServerRepositoryProvider).load()).valueOrNull,
);

/// Saves, checks and removes the CI server, refreshing [ciServerProvider].
class CiServerController extends Notifier<void> {
  @override
  void build() {}

  /// The server as typed in, tidied; a [ValidationFailure] when it is no web
  /// address.
  Result<CiServer> parse({required String baseUrl, required String apiKey}) =>
      const NormalizeCiServer()(baseUrl: baseUrl, apiKey: apiKey);

  Future<Result<void>> check(CiServer server) =>
      ref.read(ciServerRepositoryProvider).check(server);

  Future<Result<void>> save(CiServer server) async {
    final result = await ref.read(ciServerRepositoryProvider).save(server);
    ref.invalidate(ciServerProvider);
    return result;
  }

  Future<Result<void>> clear() async {
    final result = await ref.read(ciServerRepositoryProvider).clear();
    ref.invalidate(ciServerProvider);
    return result;
  }
}

final ciServerControllerProvider = NotifierProvider<CiServerController, void>(
  CiServerController.new,
);

/// The job a link points to, for as long as a card shows it: the copy kept
/// on this computer at once, then the server's. Read from the server each
/// time a card comes into view (not again within [_every] of the last read,
/// or [_settled] once the job is over, so scrolling back and forth costs
/// nothing), then every [_every] while it waits or runs (longer after a
/// failed read), and never once it is gone from the screen.
class CiJobPreviewNotifier extends Notifier<CiJobPreview> {
  CiJobPreviewNotifier(this.url);

  final String url;

  static const _every = Duration(seconds: 15);
  static const _settled = Duration(minutes: 1);
  static const _longest = Duration(minutes: 2);

  Timer? _timer;
  StreamSubscription<CiJob?>? _changes;
  Duration _wait = _every;

  @override
  CiJobPreview build() {
    ref.onDispose(() {
      _timer?.cancel();
      _changes?.cancel();
    });
    final link = parseCiJobLink(url);
    if (link == null) return (known: false, job: null);
    return switch (ref.watch(ciServerProvider)) {
      AsyncData(value: final server?)
          when const MatchCiServer()(server, link) =>
        _follow(server, link.id),
      // Not read yet: keep the card's room until it is.
      AsyncLoading() => (known: true, job: null),
      _ => (known: false, job: null),
    };
  }

  CiJobPreview _follow(CiServer server, String id) {
    final jobs = ref.read(ciJobRepositoryProvider);
    final kept = jobs.cached(server, id);
    var stored = false;
    _changes = jobs.watch(server, id).listen((job) {
      if (job == null) return;
      stored = true;
      state = (known: true, job: job);
    });
    // [over]: the job is finished. A finished job can still change (run
    // again, its build uploaded late), just not often.
    Future<void> read({required bool over}) async {
      _timer?.cancel();
      final result = await jobs.refresh(
        server,
        id,
        fresh: over ? _settled : _every,
      );
      if (!ref.mounted) return;
      if (result.isOk) {
        _wait = _every;
      } else {
        _wait = Duration(
          seconds: math.min(_wait.inSeconds * 2, _longest.inSeconds),
        );
        // Nothing to show for it: an ordinary page then.
        if (!stored && state.job == null) state = (known: false, job: null);
      }
      if (state.job?.state.active ?? !result.isOk) {
        _timer = Timer(_wait, () => read(over: false));
      }
    }

    unawaited(read(over: !(kept?.state.active ?? true)));
    return (known: true, job: kept);
  }
}

final ciJobPreviewProvider = NotifierProvider.autoDispose
    .family<CiJobPreviewNotifier, CiJobPreview, String>(
      CiJobPreviewNotifier.new,
    );

/// The set-up server's address for a job link: see [CiJobs.origin].
final ciJobOriginProvider = Provider.autoDispose.family<String?, String>((
  ref,
  url,
) {
  final link = parseCiJobLink(url);
  final server = ref.watch(ciServerProvider).value;
  if (link == null || server == null || !const MatchCiServer()(server, link)) {
    return null;
  }
  return Uri.tryParse(server.baseUrl)?.origin;
});

/// Where a phone on the set-up server's network reaches it (see
/// [FindCiLanOrigin]). Kept: read once a run, and again only for another
/// server; a failed read is null, so the server's own address is used.
final ciServerLanOriginProvider = FutureProvider<String?>((ref) async {
  final server = await ref.watch(ciServerProvider.future);
  if (server == null) return null;
  final network = await ref.read(ciServerRepositoryProvider).network(server);
  final value = network.valueOrNull;
  return value == null ? null : const FindCiLanOrigin()(value);
});

/// [CiJobs.lanOrigin] for one job link.
final ciJobLanOriginProvider = Provider.autoDispose.family<String?, String>((
  ref,
  url,
) {
  if (ref.watch(ciJobOriginProvider(url)) == null) return null;
  return ref.watch(ciServerLanOriginProvider).value;
});

/// [CiJobs] as the chat uses it, wired in `main.dart`.
class RiverpodCiJobs implements CiJobs {
  RiverpodCiJobs(this._ref);

  final Ref _ref;

  @override
  ProviderListenable<CiJobPreview> preview(String url) =>
      ciJobPreviewProvider(url);

  @override
  ProviderListenable<String?> origin(String url) => ciJobOriginProvider(url);

  @override
  ProviderListenable<String?> lanOrigin(String url) =>
      ciJobLanOriginProvider(url);

  @override
  Future<Result<void>> run(String url, CiJobCommand command) async {
    final link = parseCiJobLink(url);
    final server = await _ref.read(ciServerProvider.future);
    if (link == null ||
        server == null ||
        !const MatchCiServer()(server, link)) {
      return const Err(NotFoundFailure('No CI server is set up for this link'));
    }
    return _ref.read(ciJobRepositoryProvider).run(server, link.id, command);
  }
}
