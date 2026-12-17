import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';

import '../../../../core/error/result.dart';
import '../../domain/entities/chat_cache_usage.dart';
import 'chat_providers.dart';

/// Disk space used by chat attachments (re-read when the dialog opens).
final chatCacheUsageProvider =
    FutureProvider.autoDispose<Result<ChatCacheUsage>>((ref) async {
      final last = ref.read(chatLastCacheUsageProvider.notifier);
      final usage = await ref.watch(chatRepositoryProvider).cacheUsage();
      if (usage case Ok(:final value)) last.state = value;
      return usage;
    });

/// The last such reading: what opens with it shows figures at once, while the
/// disk is read again.
final chatLastCacheUsageProvider = StateProvider<ChatCacheUsage?>(
  (ref) => null,
);
