import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../cache/lru_cache_singleton.dart';
import '../download/download_status.dart';
import '../download/download_task.dart';
import '../ext/file_ext.dart';
import '../ext/int_ext.dart';
import '../ext/log_ext.dart';
import '../ext/socket_ext.dart';
import '../ext/string_ext.dart';
import '../ext/uri_ext.dart';
import '../global/config.dart';
import '../proxy/video_proxy.dart';
import 'url_parser.dart';

/// MP4 URL parser implementation.
/// Handles caching, downloading, and parsing of MP4 video files.
class UrlParserMp4 implements UrlParser {
  /// Retrieves cached data for the given [task] from memory or file.
  ///
  /// Returns a [Uint8List] containing the cached data if available,
  /// or `null` if the data is not cached.
  @override
  Future<Uint8List?> cache(DownloadTask task) async {
    Uint8List? dataMemory = await LruCacheSingleton().memoryGet(task.matchUrl);
    if (dataMemory != null) {
      logD(
        'From memory: ${dataMemory.lengthInBytes.toMemorySize}, '
        'total memory size: ${await LruCacheSingleton().memoryFormatSize()}'
        'Request range：${task.startRange}-${task.endRange}',
      );
      return dataMemory;
    }
    Uint8List? dataFile = await LruCacheSingleton().storageGet(task.matchUrl);
    if (dataFile != null) {
      logD(
        'From file: ${task.matchUrl} '
        'Request range：${task.startRange}-${task.endRange}',
      );
      await LruCacheSingleton().memoryPut(task.matchUrl, dataFile);
      return dataFile;
    }
    return null;
  }

  /// Downloads data from the network for the given [task].
  ///
  /// Returns a [Uint8List] containing the downloaded data,
  /// or `null` if the download fails.
  @override
  Future<Uint8List?> download(DownloadTask task) async {
    logD('From network: ${task.url}');
    Uint8List? dataNetwork;
    task.cacheDir = await FileExt.createCachePath(task.uri.generateMd5);
    await VideoProxy.downloadManager.executeTask(task);
    final String key = task.matchUrl;
    await for (DownloadTask taskStream in VideoProxy.downloadManager.stream) {
      if (taskStream.matchUrl != key) continue;
      if (taskStream.status == DownloadStatus.COMPLETED) {
        dataNetwork = Uint8List.fromList(taskStream.data);
        break;
      }
      // [WorkNexus patch] Upstream waited for a completion that a failed or
      // cancelled download never sends — forever.
      if (taskStream.status == DownloadStatus.FAILED ||
          taskStream.status == DownloadStatus.CANCELLED) {
        break;
      }
    }
    return dataNetwork;
  }

  /// Parses the request and returns the data to the [socket].
  ///
  /// Handles HTTP range requests for large file downloads, splitting the file
  /// into segments (default 2MB, configurable via [Config.segmentSize]).
  ///
  /// Returns `true` if parsing and response succeed, otherwise `false`.
  @override
  Future<bool> parse(
    Socket socket,
    Uri uri,
    Map<String, String> headers,
  ) async {
    _streamOpened(uri, socket);
    try {
      // Implementation for parsing and responding to HTTP range requests.
      // Handles both Android and iOS platforms.
      RegExp exp = RegExp(r'bytes=(\d+)-(\d*)');
      RegExpMatch? rangeMatch = exp.firstMatch(headers['range'] ?? '');
      int requestRangeStart = int.tryParse(rangeMatch?.group(1) ?? '0') ?? 0;
      int requestRangeEnd = int.tryParse(rangeMatch?.group(2) ?? '0') ?? -1;
      // [WorkNexus patch] Claim the window before the length lookup: until
      // then another connection's [_dropStale] would give way the downloads
      // this one is about to ask for.
      _cursorOf[socket]?.pos =
          requestRangeStart - requestRangeStart % Config.segmentSize;
      // Any request carrying a Range header must be answered with 206. iOS
      // AVPlayer may request `Range: bytes=0-` for normal startup; the previous
      // `start > 0 || end > 0` check returned 200 for `bytes=0-`, which makes
      // the proxy look non-range-capable (delaying startup) and makes
      // ffmpeg/libmpv treat the stream as non-seekable (is_streamed=1): seeking
      // jumps to EOF and, when moov sits at the tail, the final frames decode as
      // garbage.
      bool partial = rangeMatch != null;
      List<String> responseHeaders = <String>[
        partial ? 'HTTP/1.1 206 Partial Content' : 'HTTP/1.1 200 OK',
        'Accept-Ranges: bytes',
        'Content-Type: video/mp4',
      ];

      if (Platform.isAndroid) {
        await parseAndroid(
          socket,
          uri,
          responseHeaders,
          requestRangeStart,
          requestRangeEnd,
          headers,
        );
      } else {
        await parseIOS(
          socket,
          uri,
          responseHeaders,
          requestRangeStart,
          requestRangeEnd,
          partial,
          headers,
        );
      }
      // [WorkNexus patch] Not to a player that left: a reset socket with
      // bytes still queued never flushes, and the cleanup below never ran.
      if (!socket.peerClosed) await socket.flush();
      return true;
    } catch (e) {
      // Handles any errors during parsing.
      logW('[UrlParserMp4] ⚠ ⚠ ⚠ parse error: $e');
      return false;
    } finally {
      _streamClosed(uri, socket);
      // Ensures the socket is closed after processing.
      await socket.closeOrDestroy();
      logD('Connection closed\n');
    }
  }

  /// Parses and responds to range requests on Android.
  ///
  /// Handles segmented download and response for large files.
  Future<void> parseAndroid(
    Socket socket,
    Uri uri,
    List<String> responseHeaders,
    int requestRangeStart,
    int requestRangeEnd,
    Map<String, String> headers,
  ) async {
    DownloadTask task = contentLengthTask(uri, headers);
    Uint8List? data = await cache(task);
    int contentLength = 0;
    if (data != null) {
      contentLength = int.tryParse(Utf8Codec().decode(data)) ?? 0;
    }
    if (contentLength == 0) {
      contentLength = await head(uri, headers: headers);
      await _cacheContentLength(task, contentLength);
    }

    requestRangeEnd = contentLength - 1;
    responseHeaders.add('content-length: ${contentLength - requestRangeStart}');
    responseHeaders.add(
      'content-range: bytes '
      '$requestRangeStart-$requestRangeEnd/$contentLength',
    );
    await socket.append(responseHeaders.join('\r\n'));

    bool downloading = true;
    int startRange =
        requestRangeStart - (requestRangeStart % Config.segmentSize);
    int endRange = startRange + Config.segmentSize - 1;
    int retry = 3;
    while (downloading && !socket.peerClosed) {
      // The last segment's endRange must not exceed the file's last byte. When
      // the requested range end is past EOF, some origins (e.g. Aliyun OSS) reply
      // 200 + the whole file instead of a clamped 206; the serve loop then
      // splices the file's head where its tail belongs, corrupting playback
      // around the segment boundary (jump to EOF). requestRangeEnd is the file's
      // last byte here (contentLength-1), so clamp to it.
      if (endRange > requestRangeEnd) endRange = requestRangeEnd;
      DownloadTask task = DownloadTask(
        uri: uri,
        startRange: startRange,
        endRange: endRange,
        headers: headers,
      );
      logD(
        'Start ${task.url} '
        'Request range：${task.startRange}-${task.endRange}',
      );

      // Submit following segments before serving the current segment. When the
      // current segment is already cached, the old flow returned immediately
      // and never warmed the next segment, so UI "preload" did not help the
      // next swipe.
      _cursorOf[socket]?.pos = startRange;
      await concurrent(task, headers, contentLength);
      Uint8List? data = await _awaitSegment(task, socket);
      if (socket.peerClosed) break;
      if (data == null) {
        retry--;
        if (retry == 0) {
          downloading = false;
          break;
        }
        continue;
      }

      int startIndex = 0;
      int? endIndex;
      if (startRange < requestRangeStart) {
        startIndex = requestRangeStart - startRange;
      }
      if (endRange > requestRangeEnd) {
        endIndex = requestRangeEnd - startRange + 1;
      }
      data = data.sublist(startIndex, endIndex);
      socket.done.then((value) {
        downloading = false;
      }).catchError((e) {
        downloading = false;
      });
      bool success = await socket.append(data);
      if (!success) downloading = false;
      startRange += Config.segmentSize;
      endRange = startRange + Config.segmentSize - 1;
      if (startRange > requestRangeEnd) {
        downloading = false;
      }
    }
  }

  /// Parses and responds to range requests on iOS.
  ///
  /// Handles segmented download and response for large files.
  Future<void> parseIOS(
    Socket socket,
    Uri uri,
    List<String> responseHeaders,
    int requestRangeStart,
    int requestRangeEnd,
    bool partial,
    Map<String, String> headers,
  ) async {
    final totalContentLength = await contentLength(uri, headers);
    final rangeResponse = Mp4RangeResponse.fromRequest(
      start: requestRangeStart,
      end: requestRangeEnd,
      totalLength: totalContentLength,
      partial: partial,
    );
    responseHeaders.add('content-length: ${rangeResponse.contentLength}');
    if (rangeResponse.contentRangeHeader != null) {
      responseHeaders.add(rangeResponse.contentRangeHeader!);
    }
    await socket.append(responseHeaders.join('\r\n'));

    bool downloading = true;
    int startRange =
        rangeResponse.start - (rangeResponse.start % Config.segmentSize);
    int endRange = startRange + Config.segmentSize - 1;
    int retry = 3;
    while (downloading && !socket.peerClosed) {
      // The last segment's endRange must not exceed the file's last byte. When
      // the requested range end is past EOF, some origins (e.g. Aliyun OSS) reply
      // 200 + the whole file instead of a clamped 206; the serve loop then
      // splices the file's head where its tail belongs, corrupting playback
      // around the segment boundary (jump to EOF). rangeResponse.end is the
      // resolved last byte (the request end, or contentLength-1 for `bytes=N-`),
      // so clamp to it. Note requestRangeEnd is still -1 for open-ended requests.
      if (endRange > rangeResponse.end) endRange = rangeResponse.end;
      DownloadTask task = DownloadTask(
        uri: uri,
        startRange: startRange,
        endRange: endRange,
        headers: headers,
      );
      logD(
        'Start ${task.url} '
        'Request range：${task.startRange}-${task.endRange}',
      );

      _cursorOf[socket]?.pos = startRange;
      await concurrent(
        task,
        headers,
        totalContentLength,
        lastByte: rangeResponse.end,
      );
      Uint8List? data = await _awaitSegment(task, socket);
      if (socket.peerClosed) break;
      if (data == null) {
        retry--;
        if (retry == 0) {
          downloading = false;
          break;
        }
        continue;
      }

      int startIndex = 0;
      int? endIndex;
      if (startRange < rangeResponse.start) {
        startIndex = rangeResponse.start - startRange;
      }
      if (endRange > rangeResponse.end) {
        endIndex = rangeResponse.end - startRange + 1;
      }
      data = data.sublist(startIndex, endIndex);
      socket.done.then((value) {
        downloading = false;
      }).catchError((e) {
        downloading = false;
      });
      bool success = await socket.append(data);
      if (!success) downloading = false;
      startRange += Config.segmentSize;
      endRange = startRange + Config.segmentSize - 1;
      if (startRange > rangeResponse.end) {
        downloading = false;
      }
    }
  }

  /// [WorkNexus patch] The segment [task] covers, for the player on
  /// [socket]: from the cache, else from its download — started, or an
  /// existing one (a look-ahead, a precache) raised to playback priority so
  /// neither the pool nor a hold keeps the player waiting. Null when the
  /// download failed or was cancelled, or the player went away. Upstream
  /// polled forever for an existing task without raising it: a held
  /// precache stalled playback, and a failed one hung it.
  Future<Uint8List?> _awaitSegment(DownloadTask task, Socket socket) async {
    Uint8List? data = await cache(task);
    if (data != null) return data;
    task
      ..priority = Config.playbackPriority
      ..cacheDir = await FileExt.createCachePath(task.uri.generateMd5);
    _queuedByPlayer[task] = true;
    await VideoProxy.downloadManager.executeTask(task);
    while (!socket.peerClosed) {
      data = await cache(task);
      if (data != null) {
        // Cached by a download that finished just before this one was
        // queued: drop the duplicate if it hasn't started.
        if (task.status != DownloadStatus.DOWNLOADING &&
            VideoProxy.downloadManager.allTasks.contains(task)) {
          VideoProxy.downloadManager.cancelTaskById(task.id);
        }
        return data;
      }
      // Gone without data means failed or cancelled: a completed download
      // is cached before it leaves the list.
      if (!VideoProxy.downloadManager.isTaskExit(task)) return cache(task);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return null;
  }

  /// [WorkNexus patch] Player connections open per video, by cache key, and
  /// where each is reading. Upstream let a closed video download on to its
  /// end, and kept downloading around a position the player had left.
  static final Map<String, int> _openStreams = {};
  static final Map<String, Set<_Cursor>> _cursors = {};
  static final Expando<_Cursor> _cursorOf = Expando('cursor');

  /// [WorkNexus patch] Downloads a player queued itself. Only these are
  /// cancelled once no player wants them; a precache a player raised drops
  /// back to background and still completes.
  static final Expando<bool> _queuedByPlayer = Expando('queuedByPlayer');

  /// [WorkNexus patch] The cache slot that holds a video's length, at a range
  /// no request can ask for. Upstream kept it in the `bytes=0-1` segment's
  /// slot, so a player asking for those two bytes got the length's first two
  /// digits instead.
  static DownloadTask contentLengthTask(
    Uri uri,
    Map<String, Object>? headers,
  ) =>
      DownloadTask(uri: uri, startRange: 0, endRange: -1, headers: headers);

  static String _videoKey(Uri uri) =>
      VideoProxy.urlMatcherImpl.matchCacheKey(uri).toString();

  static void _streamOpened(Uri uri, Socket socket) {
    final String key = _videoKey(uri);
    _openStreams[key] = (_openStreams[key] ?? 0) + 1;
    final _Cursor cursor = _cursorOf[socket] = _Cursor();
    (_cursors[key] ??= {}).add(cursor);
  }

  static void _streamClosed(Uri uri, Socket socket) {
    final String key = _videoKey(uri);
    final Set<_Cursor>? cursors = _cursors[key];
    cursors?.remove(_cursorOf[socket]);
    if (cursors != null && cursors.isEmpty) _cursors.remove(key);
    final int open = (_openStreams[key] ?? 1) - 1;
    if (open > 0) {
      _openStreams[key] = open;
      _dropStale(key);
      return;
    }
    _openStreams.remove(key);
    _demote(key, (_) => true);
  }

  /// Gives way the video's player downloads that no open connection's
  /// look-ahead window covers — a position the player seeked away from, or a
  /// connection it dropped.
  static void _dropStale(String key) {
    final int span = Config.lookAheadSegments * Config.segmentSize;
    final Iterable<int> positions = [
      for (final c in _cursors[key] ?? const <_Cursor>{})
        if (c.pos case final int pos) pos,
    ];
    _demote(
      key,
      (t) => !positions.any(
        (pos) => t.startRange >= pos && t.startRange < pos + span,
      ),
    );
  }

  /// Drops the video's player downloads [test] picks to background priority
  /// at once — a player's own go first, and a hold pauses them — and cancels
  /// those no player raised again within [Config.abandonGrace] (a seek can
  /// close one connection and open another).
  static void _demote(String key, bool Function(DownloadTask task) test) {
    final List<DownloadTask> lowered = VideoProxy.downloadManager.demoteWhere(
      // Player priorities only: an export (higher) is not a player's.
      (t) =>
          t.priority >= Config.lookAheadPriority &&
          t.priority <= Config.playbackPriority &&
          _videoKey(t.uri) == key &&
          test(t),
      Config.backgroundPriority,
    );
    if (lowered.isEmpty) return;
    Timer(Config.abandonGrace, () {
      VideoProxy.downloadManager.cancelWhere(
        (t) =>
            t.priority < Config.lookAheadPriority &&
            _queuedByPlayer[t] == true &&
            lowered.contains(t),
      );
    });
  }

  /// The file's length, from the cache when known (a precache or an earlier
  /// play stored it), else by a HEAD request. Public in the WorkNexus copy, so
  /// a caller needn't send its own HEAD.
  Future<int> contentLength(
    Uri uri,
    Map<String, String> headers,
  ) async {
    // Store content length in its own cache slot ([contentLengthTask]). Range
    // normalization and tail clamping both need total length, and avoiding a
    // HEAD on every iOS `bytes=0-` request keeps startup cheap.
    final task = contentLengthTask(uri, headers);
    final data = await cache(task);
    var contentLength = 0;
    if (data != null) {
      contentLength = int.tryParse(Utf8Codec().decode(data)) ?? 0;
    }
    if (contentLength == 0) {
      contentLength = await head(uri, headers: headers);
      await _cacheContentLength(task, contentLength);
    }
    return contentLength;
  }

  /// Sends a HEAD request to get the content length of the resource at [uri].
  ///
  /// Returns the content length as an [int].
  Future<int> head(Uri uri, {Map<String, Object>? headers}) async {
    Dio client = VideoProxy.httpClientBuilderImpl.create();
    if (headers != null) {
      headers.forEach((key, value) {
        String keyLower = key.toLowerCase();
        if (keyLower == 'host' && value == Config.serverUrl) return;
        if (keyLower == 'range') return;
        client.options.headers[key] = value;
      });
    }
    Response response = await client.headUri(uri);
    // Get content-length from content-range, if failed get from content-length
    String? contentRange = response.headers.value(
      HttpHeaders.contentRangeHeader,
    );
    if (contentRange != null) {
      final match = RegExp(r'bytes (\d+)-(\d+)/(\d+)').firstMatch(contentRange);
      if (match != null && match.group(3) != null) {
        String total = match.group(3)!;
        if (total.isNotEmpty && total != '0') {
          return int.parse(total);
        }
      }
    }
    String? contentLength = response.headers.value(
      HttpHeaders.contentLengthHeader,
    );
    client.close();
    return int.tryParse(contentLength ?? '-1') ?? -1;
  }

  Future<void> _cacheContentLength(
    DownloadTask task,
    int contentLength,
  ) async {
    try {
      // Content length is already known by the caller. This small metadata file
      // only speeds up later requests, so failures must not block the response.
      String filePath = '${await FileExt.createCachePath(task.uri.generateMd5)}'
          '/${task.saveFileName}';
      File file = File(filePath);
      await file.writeAsString(contentLength.toString());
      await LruCacheSingleton().storagePut(task.matchUrl, file);
    } catch (e) {
      logE('[UrlParserMp4] Cache content length failed: $e');
    }
  }

  /// Manages concurrent download tasks.
  ///
  /// [WorkNexus patch] Queues the segments after [task] — a window by
  /// position, [Config.lookAheadSegments] segments in all — at look-ahead
  /// priority, raising any queued at a lower one (a precache). Upstream kept
  /// 2 tasks of the video queued wherever they were, so after a seek the old
  /// position's downloads filled the window and the new one got a segment at
  /// a time. Downloads no open connection's window covers any more give way
  /// (see [_dropStale]). The window stops at [lastByte], the request's own
  /// end, when it asked for less than the rest of the file: a probe
  /// (`bytes=0-1`) or a read of the index at the tail needs nothing after it.
  Future<void> concurrent(
    DownloadTask task,
    Map<String, String> headers,
    int contentLength, {
    int? lastByte,
  }) async {
    _dropStale(_videoKey(task.uri));
    // Unknown total length (head failed): no upper bound to stop at.
    if (contentLength <= 0) return;
    final int span = Config.lookAheadSegments * Config.segmentSize;
    int windowEnd = task.startRange + span;
    if (windowEnd > contentLength) windowEnd = contentLength;
    if (lastByte != null && windowEnd > lastByte + 1) windowEnd = lastByte + 1;
    for (int start = task.startRange + Config.segmentSize;
        start < windowEnd;
        start += Config.segmentSize) {
      // Clamp the last warmed segment to the real file boundary. Some servers
      // reject over-wide byte ranges, which can leave a "preloaded" tail
      // segment missing.
      final DownloadTask newTask = DownloadTask(
        uri: task.uri,
        startRange: start,
        endRange: _segmentEndRange(start, contentLength),
        headers: headers,
        priority: Config.lookAheadPriority,
      );
      final String key = newTask.matchUrl;
      final DownloadTask? queued = VideoProxy.downloadManager.allTasks
          .where((e) => e.matchUrl == key)
          .firstOrNull;
      if (queued != null) {
        if (queued.priority < newTask.priority) {
          await VideoProxy.downloadManager.executeTask(newTask);
        }
        continue;
      }
      if (await LruCacheSingleton().memoryGet(key) != null) continue;
      newTask.cacheDir = await FileExt.createCachePath(newTask.uri.generateMd5);
      if (File(newTask.savePath).existsSync()) continue;
      logD("Asynchronous download start： ${newTask.toString()}");
      _queuedByPlayer[newTask] = true;
      await VideoProxy.downloadManager.executeTask(newTask);
    }
  }

  /// Whether the video is cached.
  ///
  /// [url]: The video URL to check.
  /// [headers]: Optional HTTP headers to use for the request.
  /// [cacheSegments]: Number of segments to cache.
  ///
  /// Returns `true` if the video is cached, otherwise `false`.
  @override
  Future<bool> isCached(
    String url,
    Map<String, Object>? headers,
    int cacheSegments,
  ) async {
    final uri = url.toSafeUri();
    final lengthTask = contentLengthTask(uri, headers);
    int contentLength = await head(uri, headers: headers);
    if (contentLength > 0) {
      await _cacheContentLength(lengthTask, contentLength);
    }
    if (contentLength > 0) {
      int segmentSize = contentLength ~/ Config.segmentSize +
          (contentLength % Config.segmentSize > 0 ? 1 : 0);
      if (cacheSegments > segmentSize) {
        cacheSegments = segmentSize;
      }
    }
    int count = 0;
    while (count < cacheSegments) {
      DownloadTask task = DownloadTask(uri: url.toSafeUri(), headers: headers);
      // Set the start and end range for each segment
      task.startRange += Config.segmentSize * count;
      task.endRange = task.startRange + Config.segmentSize - 1;
      count++;
      Uint8List? data = await cache(task);
      if (data == null) return false;
    }
    return true;
  }

  int _segmentEndRange(int startRange, int contentLength) {
    final endRange = startRange + Config.segmentSize - 1;
    if (contentLength <= 0) return endRange;
    final lastByte = contentLength - 1;
    return endRange > lastByte ? lastByte : endRange;
  }

  /// Pre-caches data from the network.
  ///
  /// [cacheSegments]: Number of segments to cache.<br>
  /// [downloadNow]: If true, downloads immediately; otherwise, pushes tasks to the queue.<br>
  /// [progressListen]: If true, returns a [StreamController] with progress updates.
  /// [priority]: Download task priority. Higher values are scheduled first.
  ///
  /// Returns a [StreamController] emitting progress maps, or `null` if not listening.
  @override
  Future<StreamController<Map>?> precache(
      String url,
      Map<String, Object>? headers,
      int cacheSegments,
      bool downloadNow,
      bool progressListen,
      [int priority = 1]) async {
    StreamController<Map>? _streamController;
    if (progressListen) _streamController = StreamController();
    final uri = url.toSafeUri();
    final lengthTask = contentLengthTask(uri, headers);
    int contentLength = await head(uri, headers: headers);
    if (contentLength > 0) {
      await _cacheContentLength(lengthTask, contentLength);
    }
    if (contentLength > 0) {
      int segmentSize = contentLength ~/ Config.segmentSize +
          (contentLength % Config.segmentSize > 0 ? 1 : 0);
      if (cacheSegments > segmentSize) {
        cacheSegments = segmentSize;
      }
    }
    int downloadedSize = 0;
    int totalSize = cacheSegments;
    int count = 0;
    while (count < cacheSegments) {
      DownloadTask task = DownloadTask(
        uri: uri,
        headers: headers,
        priority: priority,
      );
      task.startRange += Config.segmentSize * count;
      task.endRange = task.startRange + Config.segmentSize - 1;
      count++;
      if (downloadNow) {
        Uint8List? data = await cache(task);
        if (data != null) {
          downloadedSize += 1;
          _streamController?.sink.add({
            'progress': downloadedSize / totalSize,
            'url': task.url,
            'startRange': task.startRange,
            'endRange': task.endRange,
          });
          continue;
        }
        download(task).whenComplete(() {
          downloadedSize += 1;
          _streamController?.sink.add({
            'progress': downloadedSize / totalSize,
            'url': task.url,
            'startRange': task.startRange,
            'endRange': task.endRange,
          });
        });
      } else {
        push(task);
      }
    }
    return _streamController;
  }

  /// Pushes the [task] to the download manager for processing.
  /// If the task is already in the download manager or cache, does nothing.
  @override
  Future<void> push(DownloadTask task) async {
    Uint8List? dataMemory = await LruCacheSingleton().memoryGet(task.matchUrl);
    if (dataMemory != null) return;
    String cachePath = await FileExt.createCachePath(task.uri.generateMd5);
    File file = File('$cachePath/${task.saveFileName}');
    if (await file.exists()) return;
    task.cacheDir = cachePath;
    await VideoProxy.downloadManager.addTask(task);
  }
}

class Mp4RangeResponse {
  const Mp4RangeResponse({
    required this.start,
    required this.end,
    required this.totalLength,
    required this.partial,
  });

  factory Mp4RangeResponse.fromRequest({
    required int start,
    required int end,
    required int totalLength,
    required bool partial,
  }) {
    final resolvedEnd = end >= 0 ? end : totalLength - 1;
    return Mp4RangeResponse(
      start: start,
      end: resolvedEnd,
      totalLength: totalLength,
      partial: partial,
    );
  }

  final int start;
  final int end;
  final int totalLength;
  final bool partial;

  int get contentLength => end - start + 1;

  String? get contentRangeHeader {
    if (!partial) return null;
    return 'content-range: bytes $start-$end/$totalLength';
  }
}

/// [WorkNexus patch] Where a player connection is reading: the start of the
/// segment it serves next, null before it started.
class _Cursor {
  int? pos;
}
