import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';

import '../../../core/cache/byte_lru_cache.dart';
import '../../../core/data/mappers/mappers.dart';
import '../../../core/database/database.dart';
import '../../../core/domain/adapters/account_sync_service.dart';
import '../../../core/domain/adapters/github_pr_adapter.dart';
import '../../../core/domain/adapters/gitlab_mr_adapter.dart';
import '../../../core/domain/adapters/provider_adapter.dart';
import '../../../core/domain/adapters/provider_adapter_registry.dart';
import '../../../core/domain/adapters/ticket_detail_service.dart';
import '../../../core/domain/entities/account.dart';
import '../../../core/domain/entities/activity_event.dart';
import '../../../core/domain/entities/comment.dart';
import '../../../core/domain/entities/provider_entity.dart';
import '../../../core/domain/entities/ticket.dart';
import '../../../core/domain/repositories/sync_status_repository.dart';
import '../../../core/domain/value_objects/media_request.dart';
import '../../../core/error/failure.dart';
import '../../../core/error/result.dart';
import '../../../core/platform/credential_store.dart';
import '../../../core/platform/media_playback_priority.dart';
import '../../../core/platform/video_stream_proxy.dart';
import '../../../core/platform/video_thumbnailer.dart';
import 'attachment_file_cache.dart';
import 'merge_detail_labels.dart';
import 'provider_adapter_pool.dart';
import 'source_list_cache.dart';
import 'sync_status_tracking.dart';
import 'ticket_store.dart';

/// Provider-agnostic coordinator implementing [TicketDetailService] and [AccountSyncService].
/// Registered once, so its [ProviderAdapterPool] is the only one.
class SyncCoordinator implements TicketDetailService, AccountSyncService {
  SyncCoordinator(
    this._db,
    this._credentials, {
    required this._registry,
    AttachmentFileCache? attachmentCache,
    SyncStatusRepository? statusRepository,
    this._thumbnailer = const VideoThumbnailer(),
    VideoStreamProxy? streamProxy,
    MediaPlaybackPriority? priority,
  }) : _attachmentCache = attachmentCache ?? AttachmentFileCache(),
       _priority = priority ?? mediaPlaybackPriority,
       _streamProxy = streamProxy ?? VideoStreamProxy(),
       _statusRepo = statusRepository,
       _adapters = ProviderAdapterPool(_db, _credentials, _registry),
       _store = TicketStore(_db),
       _listCache = SourceListCache(_db);

  final AppDatabase _db;
  final CredentialStore _credentials;
  final ProviderAdapterRegistry _registry;
  final AttachmentFileCache _attachmentCache;
  final VideoThumbnailer _thumbnailer;
  final VideoStreamProxy _streamProxy;

  /// A playing video loads first: preview downloads wait for it.
  final MediaPlaybackPriority _priority;
  final SyncStatusRepository? _statusRepo;
  final ProviderAdapterPool _adapters;
  final TicketStore _store;
  final SourceListCache _listCache;
  final ByteLruCache _imageCache = ByteLruCache();
  final Map<String, DateTime> _imageMisses = {};
  static const _imageRetryAfter = Duration(minutes: 5);

  AppDatabase get db => _db;
  CredentialStore get credentials => _credentials;
  ProviderAdapterRegistry get registry => _registry;

  /// Runs the sync [action] for [accountId], reporting its sync status.
  Future<T> trackSync<T>(String accountId, Future<T> Function() action) =>
      trackSyncStatus(_statusRepo, accountId, action);

  /// Syncs in flight, by account: the launch sync and the Overview's can ask
  /// at once, and the second shares the first instead of fetching again.
  final Map<String, Future<Result<int>>> _accountSyncs = {};

  @override
  Future<Result<int>> syncAccount(Account account) {
    final running = _accountSyncs[account.id];
    if (running != null) return running;
    final run = trackSync(account.id, () => _syncAccount(account));
    _accountSyncs[account.id] = run;
    run.whenComplete(() {
      if (identical(_accountSyncs[account.id], run)) {
        _accountSyncs.remove(account.id);
      }
    }).ignore();
    return run;
  }

  Future<Result<int>> _syncAccount(Account account) async {
    final ref = account.credentialsRef;
    if (ref == null) {
      return const Err(AuthFailure('No stored credentials for this account'));
    }
    final secret = await _credentials.read(ref);
    if (secret == null) {
      return const Err(AuthFailure('Stored credentials not found in keychain'));
    }
    final adapter = buildAdapter(account, secret);
    if (adapter == null) {
      return Err(
        UnexpectedFailure(
          '${account.providerType.displayName} sync is not implemented yet',
        ),
      );
    }

    final res = await adapter.listAssignedTickets();
    switch (res) {
      case Err(:final failure):
        return Err(failure);
      case Ok(:final value):
        await upsert(account, value.tickets);
        return Ok(value.tickets.length);
    }
  }

  @override
  Future<Result<int>> syncAccountById(String accountId) async {
    final row = await (_db.select(
      _db.accounts,
    )..where((a) => a.id.equals(accountId))).getSingleOrNull();
    if (row == null) return const Err(NotFoundFailure('No such account'));
    return syncAccount(accountFromRow(row));
  }

  Future<Result<List<ProviderProduct>>> listProducts(String accountId) async {
    final adapter = await adapterFor(accountId);
    if (adapter == null) {
      return const Err(AuthFailure('No stored credentials for this account'));
    }
    final res = await adapter.listProducts();
    if (res case Ok(:final value)) {
      await _listCache.saveProducts(accountId, value);
    }
    return res;
  }

  Future<List<ProviderProduct>?> cachedProducts(String accountId) =>
      _listCache.readProducts(accountId);

  Future<Result<List<ProviderProject>>> listProjects(String accountId) async {
    final adapter = await adapterFor(accountId);
    if (adapter == null) {
      return const Err(AuthFailure('No stored credentials for this account'));
    }
    final res = await adapter.listProjects();
    if (res case Ok(:final value)) {
      final named = await _listCache.withKnownProgramNames(accountId, value);
      await _listCache.saveProjects(accountId, named);
      return Ok(named);
    }
    return res;
  }

  Future<List<ProviderProject>?> cachedProjects(String accountId) =>
      _listCache.readProjects(accountId);

  // Not tracked: one ticket's refresh (and its own failures, like a deleted
  // ticket) is no news about the account's sync.
  @override
  Future<Result<void>> syncTicketDetail(Ticket ticket) async {
    final adapter = await adapterFor(ticket.accountId);
    if (adapter == null) return const Ok(null);

    final detail = await adapter.getTicket(ticket);
    if (detail case Err(:final failure)) return Err(failure);
    final value = (detail as Ok<Ticket>).value;

    final merged = value.copyWith(
      id: ticket.id,
      accountId: ticket.accountId,
      projectId: ticket.projectId,
      labels: mergeDetailLabels(value.labels, ticket.labels),
      providerEntity: preserveLabelColors(
        value.providerEntity,
        ticket.providerEntity,
      ),
    );
    // Only rows that differ are written (an unchanged refresh must not re-run
    // every watch over these tables); compared against the stored row, so the
    // server's answer still replaces an optimistic guess.
    await _store.writeIfChanged(merged);
    // Warm its videos while the reader is still on the description.
    unawaited(_precacheVideos(merged));

    // Concurrently; `Future.wait` keeps an adapter's own exception type.
    final [
      comments as Result<List<Comment>>,
      activity as Result<List<ActivityEvent>>,
    ] = await Future.wait<Object>([
      adapter.listComments(ticket),
      adapter.listActivity(ticket),
    ]);
    await _db.transaction(() async {
      if (comments case Ok(:final value)) {
        await _store.replaceProviderComments(ticket.id, value);
      }
      if (activity case Ok(:final value)) {
        await _store.replaceActivity(ticket.id, value);
      }
    });
    return const Ok(null);
  }

  @override
  Future<Uint8List?> fetchTicketImage(Ticket ticket, String url) async {
    final key = '${ticket.accountId}|$url';
    final cached = _imageCache.get(key);
    if (cached != null) return cached;
    final now = DateTime.now();
    if (_imageMisses[key] case final missed?) {
      if (now.difference(missed) < _imageRetryAfter) return null;
      _imageMisses.remove(key);
    }
    final (projectPath, projectId) = switch (ticket.providerEntity) {
      GitLabItemEntity(:final projectPath, :final projectId) => (
        projectPath,
        projectId,
      ),
      _ => (null, null),
    };
    final Uint8List? bytes;
    try {
      final adapter = await adapterFor(ticket.accountId);
      if (adapter == null) return null;
      bytes = await adapter.fetchBytes(
        url,
        projectPath: projectPath,
        projectId: projectId?.toString(),
      );
    } catch (_) {
      // A failed request (offline, a timeout) is no answer: ask again later.
      return null;
    }
    if (bytes != null) {
      _imageCache.put(key, bytes);
    } else {
      // The provider answered "no" (a deleted file, a dead link): each try
      // costs requests and, on ZenTao, a re-login, so it rests a while.
      _imageMisses[key] = now;
    }
    return bytes;
  }

  @override
  Future<String?> cacheAttachment(Ticket ticket, TicketAttachment att) async {
    final adapter = await adapterFor(ticket.accountId);
    if (adapter == null) return null;
    try {
      final safeName = _safeName(att.title);
      final existing = await _attachmentCache.existing(att.id, safeName);
      if (existing != null) return existing;
      final bytes = await adapter.downloadBytes(att.url);
      if (bytes == null) return null;
      return await _attachmentCache.store(att.id, safeName, bytes);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<MediaRequest?> attachmentStream(
    Ticket ticket,
    TicketAttachment att,
  ) async {
    try {
      final url = att.streamUrl;
      if (url == null) return null;
      final adapter = await adapterFor(ticket.accountId);
      final origin = await adapter?.streamRequest(url);
      if (origin == null) return null;
      final local = await _streamProxy.localUri(origin.uri);
      return local == null ? null : (uri: local, headers: origin.headers);
    } on Exception {
      return null;
    }
  }

  /// Videos of a ticket worth warming at once; the rest load when opened.
  static const _precacheVideoLimit = 3;

  static const _videoExts = {'mp4', 'mov', 'm4v', 'webm'};

  Future<void> _precacheVideos(Ticket ticket) async {
    final files = switch (ticket.providerEntity) {
      ZenTaoBugEntity(:final attachments) => attachments,
      _ => const <TicketAttachment>[],
    };
    final videos = files
        .where((f) => _videoExts.contains(f.extension?.toLowerCase()))
        .take(_precacheVideoLimit);
    for (final video in videos) {
      final url = video.streamUrl;
      if (url == null) continue;
      try {
        final adapter = await adapterFor(ticket.accountId);
        final origin = await adapter?.streamRequest(url);
        if (origin == null) continue;
        await _streamProxy.precache(origin.uri, origin.headers);
      } on Exception {
        // A warm-up only: opening the video fetches what's missing.
      }
    }
  }

  /// Videos above this are only framed once opened (and so downloaded): a
  /// ticket's timeline shouldn't pull in every large recording up front.
  /// Matches chat's default auto-download limit.
  static const _thumbnailAutoDownloadBytes = 20 * 1024 * 1024;

  @override
  Future<Uint8List?> attachmentThumbnail(
    Ticket ticket,
    TicketAttachment att,
  ) async {
    final safeName = _safeName(att.title);
    final existing = await _attachmentCache.existing(att.id, safeName);
    if (existing == null && (att.size ?? 0) > _thumbnailAutoDownloadBytes) {
      return null;
    }
    // A preview frame can wait: a playing video loads first.
    if (existing == null) await _priority.idle();
    final path = existing ?? await cacheAttachment(ticket, att);
    if (path == null) return null;
    return _thumbnailer.thumbnailOf(path);
  }

  @override
  Future<Result<int>> attachmentStorageBytes() async {
    try {
      final sizes = await Future.wait([
        _attachmentCache.sizeBytes(),
        _streamProxy.sizeBytes(),
      ]);
      return Ok(sizes[0] + sizes[1]);
    } on FileSystemException catch (e) {
      return Err(StorageFailure(e.message, cause: e));
    }
  }

  @override
  Future<Result<void>> clearAttachmentStorage() async {
    try {
      await _attachmentCache.purge();
      await _streamProxy.clear();
      return const Ok(null);
    } on FileSystemException catch (e) {
      return Err(StorageFailure(e.message, cause: e));
    }
  }

  Future<void> purgeAttachmentCache() => _attachmentCache.purge();

  @override
  Future<String?> saveAttachmentToDownloads(
    String cachedPath,
    String name,
  ) async {
    try {
      final home = Platform.environment['HOME'];
      if (home == null) return null;
      final downloads = Directory('$home/Downloads');
      if (!await downloads.exists()) return null;
      final dest = File('${downloads.path}/${_safeName(name)}');
      await File(cachedPath).copy(dest.path);
      await Process.run('open', ['-R', dest.path]);
      return dest.path;
    } catch (_) {
      return null;
    }
  }

  String _safeName(String name) =>
      name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '_');

  @override
  Future<Result<void>> postComment(Ticket ticket, String body) async {
    final adapter = await adapterFor(ticket.accountId);
    if (adapter == null) {
      return const Err(AuthFailure('No stored credentials for this account'));
    }
    final res = await adapter.postComment(ticket, body);
    switch (res) {
      case Err(:final failure):
        return Err(failure);
      case Ok():
        return syncTicketDetail(ticket);
    }
  }

  @override
  Future<Result<void>> assignTicket(
    Ticket ticket, {
    required String assignee,
    String? comment,
    double? left,
  }) async {
    final adapter = await adapterFor(ticket.accountId);
    if (adapter == null) {
      return const Err(AuthFailure('No stored credentials for this account'));
    }
    final res = await adapter.assignTicket(
      ticket,
      assignee: assignee,
      comment: comment,
      left: left,
    );
    if (res case Err(:final failure)) return Err(failure);
    return syncTicketDetail(ticket);
  }

  @override
  Future<Result<void>> setReviewers(Ticket ticket, List<String> logins) async {
    final adapter = await adapterFor(ticket.accountId);
    if (adapter == null) {
      return const Err(AuthFailure('No stored credentials for this account'));
    }
    final Result<void> res;
    if (adapter is GitLabMrAdapter) {
      res = await adapter.setReviewers(ticket, logins);
    } else if (adapter is GitHubPrAdapter) {
      res = await adapter.setReviewers(ticket, logins);
    } else {
      return const Err(UnexpectedFailure('Reviewers are GitLab/GitHub only'));
    }
    if (res case Err(:final failure)) return Err(failure);
    return syncTicketDetail(ticket);
  }

  @override
  Future<Result<List<ProviderUser>>> listUsers(Ticket ticket) async {
    final adapter = await adapterFor(ticket.accountId);
    if (adapter == null) return const Ok(<ProviderUser>[]);
    if (adapter is GitLabMrAdapter) return adapter.listProjectMembers(ticket);
    if (adapter is GitHubPrAdapter) return adapter.listRepoAssignees(ticket);
    return adapter.listUsers();
  }

  Future<Result<void>> runOptimisticAction(
    Ticket ticket,
    Ticket optimistic,
    Future<Result<void>> Function() action,
  ) async {
    await optimisticallyUpdateTicket(optimistic);
    final Result<void> res;
    try {
      res = await action();
    } catch (_) {
      await rollbackTicket(ticket);
      rethrow;
    }
    if (res case Err(:final failure)) {
      await rollbackTicket(ticket);
      return Err(failure);
    }
    // The action already landed on the server: a failed refresh must not roll
    // the ticket back to its pre-action state, so it runs outside the try.
    await syncTicketDetail(ticket);
    return const Ok(null);
  }

  Future<void> optimisticallyUpdateTicket(Ticket ticket) async {
    await _db
        .into(_db.tickets)
        .insertOnConflictUpdate(ticketToCompanion(ticket));
  }

  Future<void> rollbackTicket(Ticket ticket) =>
      optimisticallyUpdateTicket(ticket);

  /// Drops ticket [ticketId] from the local database (it was deleted on the
  /// provider), so every board and list reading it loses it at once.
  Future<void> removeTicket(String ticketId) => _store.remove(ticketId);

  Future<Object?> rawClientFor(String accountId) async {
    final adapter = await adapterFor(accountId);
    return adapter?.rawClient;
  }

  ProviderAdapter? buildAdapter(Account account, String secret) =>
      _adapters.build(account, secret);

  Future<ProviderAdapter?> adapterFor(String accountId) =>
      _adapters.forAccount(accountId);

  Future<void> upsert(Account account, List<Ticket> tickets) =>
      _store.writeSynced(account, tickets);
}
