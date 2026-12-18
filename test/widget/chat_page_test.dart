import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/error/failure.dart';
import 'package:work_nexus/core/error/result.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/core/theme/app_motion.dart';
import 'package:work_nexus/core/theme/app_palette.dart';
import 'package:work_nexus/core/theme/app_theme.dart';
import 'package:work_nexus/core/theme/chat_colors.dart';
import 'package:work_nexus/core/util/fold_text.dart';
import 'package:work_nexus/core/widgets/app_entrance.dart';
import 'package:work_nexus/core/widgets/file_drop_target.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_cache_usage.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_conversation.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_message.dart';
import 'package:work_nexus/features/chat/domain/entities/chat_user.dart';
import 'package:work_nexus/features/chat/domain/entities/message_reaction.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_group_repository.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_info_panel_preference.dart';
import 'package:work_nexus/features/chat/domain/repositories/chat_repository.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_avatar_crop.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_connection_status.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_presence.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_timeline_extent.dart';
import 'package:work_nexus/features/chat/domain/value_objects/chat_typing_signal.dart';
import 'package:work_nexus/features/chat/domain/value_objects/message_content.dart';
import 'package:work_nexus/features/chat/presentation/pages/chat_page.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_group_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_info_panel_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_search_providers.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_staged_files_provider.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_trust_preview.dart';
import 'package:work_nexus/features/chat/presentation/providers/chat_typing_providers.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_composer.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_composer_box.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_composer_controller.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_composer_field.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_face_stack.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_files_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_info_members.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_info_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_list_tabs.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_member_row.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_panel_toggle.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_field.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_result_row.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_search_strip.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_side_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_staged_files.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_strip_pin.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_thread_header.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_typing_bubble.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_typing_debug_button.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_wallpaper.dart';
import 'package:work_nexus/features/chat/presentation/widgets/chat_work_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/conversation_list_pane.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_list.dart';
import 'package:work_nexus/features/chat/presentation/widgets/message_list_item.dart';
import 'package:work_nexus/features/chat/presentation/widgets/pinned_messages_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/reply_thread_panel.dart';
import 'package:work_nexus/features/chat/presentation/widgets/scroll_to_latest_button.dart';
import 'package:work_nexus/l10n/app_localizations.dart';

/// In-memory [ChatRepository] that records the commands it receives.
class _FakeChatRepository implements ChatRepository, ChatGroupRepository {
  ChatConnectionStatus status = const ChatConnectionStatus.online(
    selfUserId: 40,
  );
  final calls = <String>[];

  /// Pinned in the team chat.
  List<int> pinned = const [];

  /// When set, the team chat has this many stored messages (index and
  /// server id 1..[longChat]) for jump windows to page through.
  int? longChat;

  static final _at = DateTime(2026, 10, 8, 9, 30);

  ChatMessage _msg(
    String gid,
    int sender,
    String text, {
    SendState state = SendState.sent,
    int? serverId,
  }) => ChatMessage(
    accountId: 'acc',
    gid: gid,
    serverId: serverId,
    chatGid: 'g1',
    senderId: sender,
    sentAt: _at,
    content: MessageContent.text(text),
    isMine: sender == 40,
    sendState: state,
  );

  @override
  Stream<ChatConnectionStatus> watchStatus(String accountId) =>
      Stream.value(status);

  @override
  Stream<ChatMessage> watchIncoming() => const Stream.empty();

  // Sync: the controller is made outside the test's fake-async zone, so an
  // async one would deliver on a microtask `pump` never runs.
  final typingSignals = StreamController<ChatTypingSignal>.broadcast(
    sync: true,
  );

  @override
  Stream<ChatTypingSignal> watchTyping(String accountId) =>
      typingSignals.stream;

  @override
  Future<Result<void>> sendTyping(
    String accountId,
    String chatGid, {
    required bool typing,
  }) async {
    calls.add('typing $chatGid $typing');
    return const Ok(null);
  }

  @override
  Future<Result<void>> setGroupAvatar(
    String a,
    String c, {
    String? text,
    String? color,
    Uint8List? image,
  }) async => const Ok(null);

  @override
  Future<Result<void>> renameGroupChat(String a, String c, String n) async =>
      const Ok(null);

  @override
  Future<Result<void>> dismissGroupChat(String a, String c) async =>
      const Ok(null);

  @override
  Future<Result<void>> leaveGroupChat(String a, String c) async =>
      const Ok(null);

  @override
  Future<Result<void>> addGroupMembers(String a, String c, List<int> u) async =>
      const Ok(null);

  @override
  Future<Result<void>> removeGroupMembers(
    String a,
    String c,
    List<int> u,
  ) async => const Ok(null);

  @override
  Future<Result<void>> setMyAvatar(
    String a,
    Uint8List image, {
    ChatAvatarCrop? crop,
  }) async => const Ok(null);

  @override
  Future<Result<void>> refreshUsers(String a) async => const Ok(null);

  @override
  Future<Result<String>> createGroupChat(
    String a, {
    required String name,
    required List<int> memberIds,
    bool isPublic = false,
  }) async => const Ok('new');

  @override
  Future<Result<void>> setChatCategory(
    String a,
    List<String> g,
    String c,
  ) async => const Ok(null);

  @override
  Future<Result<void>> setGroupSettings(
    String a,
    String c, {
    required bool isPublic,
    required bool adminInvite,
    required String committers,
  }) async => const Ok(null);

  @override
  Future<Result<void>> setGroupAdmins(
    String a,
    String c,
    List<int> u, {
    required bool admin,
  }) async => const Ok(null);

  @override
  Future<Result<void>> transferGroupOwnership(
    String a,
    String c,
    int u,
  ) async => const Ok(null);

  @override
  Future<Result<Duration>> videoDuration(String a, MessageContent v) async =>
      const Ok(Duration(minutes: 1, seconds: 23));

  @override
  Stream<List<ChatMessage>> watchAttachments(String a, String c) =>
      Stream.value(const []);

  @override
  Stream<List<ChatMessage>> watchLinkMessages(String a, String c) =>
      Stream.value(const []);

  @override
  Future<Result<ChatCacheUsage>> cacheUsage() async => const Ok(
    ChatCacheUsage(
      totalBytes: 734003200,
      limitBytes: 2147483648,
      chats: [
        ChatCacheChatUsage(accountId: 'acc', chatGid: 'g1', bytes: 524288000),
        ChatCacheChatUsage(
          accountId: 'acc',
          chatGid: '31&40',
          bytes: 104857600,
        ),
      ],
    ),
  );

  @override
  Future<Result<void>> clearCache({String? accountId, String? chatGid}) async =>
      const Ok(null);

  @override
  void setCacheLimit(int bytes) {}

  @override
  void setReactions(bool on) {}

  @override
  Stream<double> watchDownloadProgress(String a, MessageContent c) =>
      const Stream.empty();

  @override
  void cancelDownload(String a, MessageContent c) {}

  @override
  Future<Result<Map<String, String>>> roleNames(String a) async =>
      const Ok({'op': 'Operations'});

  @override
  void setVideoAutoDownloadLimit(int bytes) {}

  @override
  Future<bool> isAttachmentCached(String a, MessageContent c) async => true;

  @override
  Stream<int?> watchSelfUserId(String a) => Stream.value(40);

  @override
  Future<Result<String>> openDirectChat(String a, int u) async => Ok('$u&40');

  @override
  Future<Result<void>> setMessagePinned(
    String a,
    String c,
    int id, {
    required bool pinned,
  }) async => const Ok(null);

  List<int> memberIds = const [];

  @override
  Future<Result<List<int>>> members(String a, String c) async => Ok(memberIds);

  @override
  Stream<List<ChatConversation>> watchConversations(String accountId) =>
      Stream.value([
        ChatConversation(
          accountId: 'acc',
          gid: 'g1',
          type: ChatType.group,
          name: 'VN Mobile Team',
          unreadCount: 3,
          lastActiveAt: _at,
          lastMessage: _msg('m2', 31, 'hi [@Thanh](@#40)', serverId: 502),
          pinnedMessageIds: pinned,
        ),
        ChatConversation(
          accountId: 'acc',
          gid: '31&40',
          type: ChatType.one2one,
          name: '',
          peerUserId: 31,
          lastActiveAt: _at,
        ),
      ]);

  @override
  Stream<List<ChatUser>> watchUsers(String accountId) => Stream.value(const [
    ChatUser(accountId: 'acc', userId: 31, account: 'dyno', realname: 'Dyno'),
  ]);

  @override
  Stream<List<ChatMessage>> watchMessages(
    String accountId,
    String chatGid, {
    int limit = 50,
    bool reactions = true,
  }) => Stream.value([
    _msg('m1', 40, 'xin chào'),
    _msg('m2', 31, 'hi [@Thanh](@#40)', serverId: 502),
    _msg('m3', 40, 'lost', state: SendState.failed),
  ]);

  @override
  Future<Result<void>> connect(String accountId) async {
    calls.add('connect');
    return const Ok(null);
  }

  @override
  Future<void> disconnect(String accountId) async {}

  @override
  Future<Result<void>> trustCertificate(String a, String fingerprint) async {
    calls.add('trust $fingerprint');
    return const Ok(null);
  }

  @override
  Future<Result<void>> refreshMessages(String a, String chatGid) async {
    calls.add('refresh $chatGid');
    return const Ok(null);
  }

  @override
  Future<Result<int>> loadOlderMessages(
    String a,
    String chatGid, {
    int? beforeServerId,
    bool inWindow = false,
    int? pageSize,
  }) async => const Ok(0);

  @override
  Stream<List<ChatMessage>> watchMessagesInRange(
    String a,
    String chatGid, {
    required int fromIndex,
    required int toIndex,
    bool reactions = true,
  }) => Stream.value([
    if (longChat case final total?)
      for (var i = fromIndex; i <= toIndex && i <= total; i++)
        // Tall rows: a page of them reaches past the laid-out rows.
        _msg(
          'h$i',
          31,
          'message $i\nline\nline\nline\nline',
          serverId: i,
        ).copyWith(index: i)
    else ...[
      _msg(
        'old1',
        31,
        'the very first message',
        serverId: 1,
      ).copyWith(index: 1),
      _msg('old2', 40, 'the second one', serverId: 2).copyWith(index: 2),
    ],
  ]);

  @override
  Future<Result<({int from, int to})?>> loadMessagesAround(
    String a,
    String chatGid,
    int serverId,
  ) async {
    calls.add('around $serverId');
    if (longChat != null) return Ok((from: serverId - 25, to: serverId + 25));
    return const Ok((from: 1, to: 2));
  }

  @override
  Future<Result<int>> loadNewerMessages(
    String a,
    String chatGid, {
    required int afterServerId,
  }) async => const Ok(0);

  @override
  Future<Result<int?>> joinWindowToTimeline(
    String a,
    String chatGid, {
    required int fromIndex,
    required int toIndex,
  }) async => const Ok(null);

  @override
  Future<Result<int>> countAdjacentMessages(
    String a,
    String chatGid, {
    required int index,
    required bool older,
    required int limit,
  }) async {
    final total = longChat;
    if (total == null || older) return const Ok(0);
    calls.add('newer $index');
    return Ok(math.min(limit, total - index));
  }

  @override
  Future<Result<int>> countOlderMessages(
    String a,
    String chatGid, {
    required DateTime before,
  }) async => const Ok(0);

  @override
  Future<Result<ChatTimelineExtent>> timelineExtent(
    String a,
    String chatGid,
  ) async => const Ok(ChatTimelineExtent(count: 0));

  @override
  Future<Result<int>> messageCount(String a, String chatGid) async =>
      const Ok(0);

  @override
  Future<Result<List<ChatMessage>>> searchMessages(
    String accountId, {
    String? chatGid,
    required String query,
    DateTime? since,
    int? limit,
  }) async {
    calls.add('search $chatGid $query');
    const fold = FoldText();
    final all = [
      _msg('m1', 40, 'xin chào'),
      _msg('m2', 31, 'hi [@Thanh](@#40)', serverId: 502),
      _msg('m3', 40, 'lost', state: SendState.failed),
    ];
    final matches = [
      for (final m in all)
        if (m.content is TextContent &&
            fold((m.content as TextContent).text).contains(fold(query)))
          m,
    ];
    return Ok(matches);
  }

  @override
  Future<Result<void>> sendText(
    String a,
    String chatGid,
    String text, {
    int? replyToId,
    bool markdown = false,
  }) async {
    calls.add('send $chatGid $text');
    if (replyToId != null) calls.add('answers $replyToId');
    return const Ok(null);
  }

  @override
  Future<Result<void>> retrySend(String a, String messageGid) async {
    calls.add('retry $messageGid');
    return const Ok(null);
  }

  @override
  Future<Result<void>> markRead(String a, String chatGid) async {
    calls.add('read $chatGid');
    return const Ok(null);
  }

  @override
  Future<Result<Uint8List>> loadAttachment(
    String a,
    MessageContent c, {
    bool thumbnail = false,
  }) async => const Err(NotFoundFailure('none'));

  // Members added after these tests were written; not exercised here yet.
  @override
  Stream<ChatMessage?> watchMessage(String a, String c, int id) => Stream.value(
    id == 502 ? _msg('m2', 31, 'hi [@Thanh](@#40)', serverId: 502) : null,
  );

  @override
  Stream<List<ChatMessage>> watchReplies(String a, String c) =>
      Stream.value(const []);

  @override
  Stream<Map<int, List<MessageReaction>>> watchReactions(String a, String c) =>
      Stream.value(const {});

  @override
  Future<Result<void>> fetchMessages(String a, String c, List<int> ids) async =>
      const Ok(null);

  @override
  Future<Result<void>> sendFile(
    String a,
    String c, {
    required String name,
    required Uint8List bytes,
    String? mimeType,
    int? replyToId,
  }) async {
    calls.add('file $c $name');
    if (replyToId != null) calls.add('answers $replyToId');
    return const Ok(null);
  }

  @override
  Future<Result<void>> saveAttachmentCopy(
    String a,
    MessageContent c,
    String t,
  ) async => const Ok(null);

  @override
  Future<String?> savedAttachmentCopy(String a, MessageContent c) async => null;

  @override
  Future<Result<void>> cancelUpload(String a, String g) async => const Ok(null);

  @override
  Future<Result<void>> setMyPresence(String a, ChatPresence p) async =>
      const Ok(null);

  @override
  Future<Result<void>> setChatStarred(
    String a,
    String c, {
    required bool starred,
  }) async => const Ok(null);

  @override
  Future<Result<void>> setChatMuted(
    String a,
    String c, {
    required bool muted,
  }) async {
    calls.add('mute $c $muted');
    return const Ok(null);
  }

  @override
  Future<Result<void>> sendEmoji(
    String a,
    String c,
    String code, {
    int? replyToId,
  }) async {
    calls.add('emoji $c $code');
    return const Ok(null);
  }

  @override
  Future<Result<void>> sendCode(
    String a,
    String c, {
    required String code,
    required String language,
    String? name,
    int? replyToId,
  }) async => const Ok(null);

  @override
  Future<Result<void>> retract(String a, String g) async => const Ok(null);

  @override
  Future<Result<void>> forwardMessage(String a, String g, String to) async =>
      const Ok(null);

  @override
  Stream<double> watchUploadProgress(String g) => const Stream.empty();

  @override
  Uint8List? pendingUploadBytes(String g) => null;

  @override
  Future<Result<Uint8List>> pendingVideoThumbnail(String g, String n) async =>
      const Err(NotFoundFailure('none'));

  @override
  Future<Result<String>> attachmentFile(String a, MessageContent c) async =>
      const Err(NotFoundFailure('none'));

  @override
  Future<Result<Uri>> videoStream(String a, MessageContent c) async =>
      const Err(NotFoundFailure('none'));

  @override
  Future<Result<Uint8List>> videoThumbnail(String a, MessageContent v) async =>
      const Err(NotFoundFailure('none'));

  @override
  Future<Result<int>> memberCount(String a, String c) async => const Ok(3);
}

/// Keeps whether the side panel shows, as the saved setting does.
class _PanelPreference implements ChatInfoPanelPreference {
  bool _visible = true;

  @override
  Future<Result<bool>> isVisible() async => Ok(_visible);

  @override
  Future<Result<void>> setVisible(bool visible) async {
    _visible = visible;
    return const Ok(null);
  }
}

/// Opens the side panel's Info tab (the last one, out of sight in the test
/// font's wide letters).
Future<void> openInfoTab(WidgetTester tester) async {
  final tab = find.text('Info');
  await tester.ensureVisible(tab);
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// The files waiting in the composer.
final waitingFiles = find.descendant(
  of: find.byType(ChatStagedFiles),
  matching: find.byType(Wrap),
);

/// The search button's tooltip, which names its shortcut too.
final _searchTooltip = RegExp('^Search in conversation');

void main() {
  late _FakeChatRepository repo;

  /// What a paste finds on the clipboard: only text, unless a test says.
  late Future<List<ClipboardFile>?> Function() clipboard;

  setUp(() {
    repo = _FakeChatRepository();
    clipboard = () async => null;
  });

  Future<void> pumpChat(
    WidgetTester tester, {
    Size size = const Size(1400, 900),
    String search = '',
    bool previewTrust = false,
    bool typingDebugButton = false,
    bool onScreen = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatOpenProvider.overrideWithValue(true),
          chatSearchProvider.overrideWith((ref) => search),
          if (previewTrust)
            chatTrustPreviewProvider.overrideWith(
              (ref) => kChatTrustPreviewRequest,
            ),
          chatRepositoryProvider.overrideWithValue(repo),
          chatGroupRepositoryProvider.overrideWithValue(repo),
          chatInfoPanelPreferenceProvider.overrideWithValue(_PanelPreference()),
          chatTypingClockProvider.overrideWithValue(tester.binding.clock.now),
          chatClipboardFilesProvider.overrideWithValue(() => clipboard()),
          chatAccountsProvider.overrideWithValue(const [
            Account(
              id: 'acc',
              workspaceId: 'ws',
              providerType: ProviderType.zentao,
              handle: 'Thanh',
            ),
          ]),
        ],
        child: MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: buildAppTheme(
            variant: AppThemeVariant.light,
            surface: SurfaceStyle.outline,
            density: AppDensity.comfortable,
          ),
          home: Scaffold(
            body: Column(
              children: [
                // It lives in the title bar, outside the chat view.
                if (typingDebugButton) const ChatTypingDebugButton(),
                // The viewport keeps a place it left mounted, not ticking.
                Expanded(
                  child: TickerMode(enabled: onScreen, child: const ChatPage()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openTeamChat(WidgetTester tester) async {
    await tester.tap(find.text('VN Mobile Team'));
    await tester.pumpAndSettle();
  }

  testWidgets('lists chats with titles, previews and unread counts', (
    tester,
  ) async {
    await pumpChat(tester);

    expect(find.text('VN Mobile Team'), findsOneWidget);
    expect(find.text('Dyno'), findsOneWidget, reason: '1:1 titled by peer');
    expect(
      find.text('Dyno: hi @Thanh', findRichText: true),
      findsOneWidget,
      reason: 'mention flattened, group preview names its sender',
    );
    expect(find.text('3'), findsWidgets);
    expect(find.text('Select a conversation'), findsOneWidget);
  });

  testWidgets('a narrow window narrows the chat list but keeps its search, '
      'filter tabs and last messages', (tester) async {
    await pumpChat(tester, size: const Size(700, 900));

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ConversationListPane)).width, 240);
    expect(find.byType(ChatSearchField), findsOneWidget);
    expect(find.byType(ChatListTabs), findsOneWidget);
    expect(find.text('Dyno: hi @Thanh', findRichText: true), findsOneWidget);
  });

  testWidgets('a chat row shows the hand cursor under the mouse', (
    tester,
  ) async {
    await pumpChat(tester);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('VN Mobile Team')));
    await tester.pump();

    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.click,
    );
  });

  group('searching a chat', () {
    const thread = (accountId: 'acc', chatGid: 'g1');
    final field = find.descendant(
      of: find.byType(ChatSearchPanel),
      matching: find.byType(TextField),
    );

    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(ChatPage)));

    Future<void> search(WidgetTester tester, String text) async {
      await tester.tap(find.byTooltip(_searchTooltip).first);
      await tester.pumpAndSettle();
      await tester.enterText(field, text);
      await tester.pumpAndSettle();
    }

    /// The marked words in the messages, and the colour they are marked in.
    List<(String, Color)> marked(WidgetTester tester) {
      final out = <(String, Color)>[];
      for (final text in tester.widgetList<RichText>(
        find.descendant(
          of: find.byType(MessageList),
          matching: find.byType(RichText),
        ),
      )) {
        text.text.visitChildren((span) {
          if (span is TextSpan) {
            if (span.style?.backgroundColor case final colour?) {
              out.add((span.text!, colour));
            }
          }
          return true;
        });
      }
      return out;
    }

    testWidgets('lists the results in the panel beside it, under which the '
        'pins and the tab stay as they were', (tester) async {
      repo.pinned = const [502];
      await pumpChat(tester);
      await openTeamChat(tester);
      await openInfoTab(tester);

      await search(tester, 'chao');
      expect(find.byType(ChatSidePanelTabs), findsNothing);
      expect(find.byType(ChatSearchResultRow), findsOneWidget);
      expect(find.byType(ChatStripPin), findsOneWidget);
      expect(find.byType(ChatSearchStrip), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchPanel), findsNothing);
      expect(find.byType(ChatInfoPanel), findsOneWidget);
    });

    testWidgets('marks the words in the messages, stronger in the one gone '
        'to', (tester) async {
      await pumpChat(tester);
      await openTeamChat(tester);
      final c = tester.element(find.byType(MessageList)).chatColors;
      await search(tester, 'HI');
      expect(marked(tester), [('hi', c.searchHitOther)]);

      await tester.tap(find.byType(ChatSearchResultRow));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(marked(tester), [('hi', c.searchHit)]);

      await tester.tap(find.byTooltip(_searchTooltip).first);
      await tester.pumpAndSettle();
      expect(marked(tester), isEmpty);
    });

    testWidgets('a reply thread opened meanwhile goes back to the results, '
        'one open before comes back after them', (tester) async {
      await pumpChat(tester);
      await openTeamChat(tester);
      final open = containerOf(
        tester,
      ).read(openReplyThreadProvider(thread).notifier);
      open.state = 502;
      await tester.pumpAndSettle();
      await search(tester, 'chao');
      expect(find.byType(ReplyThreadPanel), findsNothing);

      open.state = 502;
      await tester.pumpAndSettle();
      expect(find.byType(ReplyThreadPanel), findsOneWidget);
      expect(find.byType(ChatSearchStrip), findsOneWidget);
      await tester.tap(find.byTooltip('Back to the panel'));
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchResultRow), findsOneWidget);
      expect(find.byType(ChatSearchStrip), findsNothing);

      await tester.tap(find.byTooltip('Close search (Esc)'));
      await tester.pumpAndSettle();
      expect(find.byType(ReplyThreadPanel), findsOneWidget);
    });

    testWidgets('the panel button hides the results but not the search; '
        'another panel ends it', (tester) async {
      repo.pinned = const [502];
      await pumpChat(tester);
      await openTeamChat(tester);
      await search(tester, 'chao');

      await tester.tap(find.byType(ChatPanelToggle));
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchPanel), findsNothing);
      expect(find.byType(ChatSidePanelTabs), findsNothing);
      expect(find.byType(ChatSearchStrip), findsOneWidget);
      expect(find.byType(ChatStripPin), findsNothing);

      await tester.tap(find.byType(ChatPanelToggle));
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchResultRow), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(ChatThreadHeader),
          matching: find.text('VN Mobile Team'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ChatInfoPanel), findsOneWidget);
      expect(find.byType(ChatSearchStrip), findsNothing);
      expect(
        containerOf(tester).read(chatThreadSearchProvider(thread)).isOpen,
        isFalse,
      );
    });

    testWidgets('a search started while the last one still slides out starts '
        'empty', (tester) async {
      await pumpChat(tester, size: const Size(1000, 700));
      await openTeamChat(tester);
      await search(tester, 'chao');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byType(ChatSearchPanel), findsOneWidget);

      await tester.tap(find.byTooltip(_searchTooltip).first);
      await tester.pumpAndSettle();
      final box = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      expect(box.controller.text, isEmpty);
      expect(box.focusNode.hasFocus, isTrue);
    });

    testWidgets('keys go on stepping once the results made way, and leave '
        'what is written in the chat alone', (tester) async {
      await pumpChat(tester, size: const Size(1000, 700));
      await openTeamChat(tester);
      final input = find.descendant(
        of: find.byType(ChatComposer),
        matching: find.byType(EditableText),
      );
      await tester.enterText(input, 'half a thought');
      await search(tester, 'h');
      bool writing() => tester.widget<EditableText>(input).focusNode.hasFocus;
      String? picked() =>
          containerOf(tester).read(chatThreadSearchProvider(thread)).picked;

      await tester.tap(find.byType(ChatSearchResultRow).first);
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchStrip), findsOneWidget);
      expect(writing(), isFalse);
      expect(picked(), 'm1');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked(), 'm2');
      expect(repo.calls.where((c) => c.startsWith('send')), isEmpty);

      await tester.tap(find.text('Results'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: field, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(writing(), isTrue);
      expect(find.text('half a thought'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('without room the results lie over the chat: a click beside '
        'them uncovers it, and ends a search for nothing', (tester) async {
      await pumpChat(tester, size: const Size(1000, 700));
      await openTeamChat(tester);
      await search(tester, 'chao');
      await tester.tapAt(const Offset(500, 400));
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchPanel), findsNothing);
      expect(find.byType(ChatSearchStrip), findsOneWidget);

      await tester.tap(find.text('Results'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '');
      await tester.tapAt(const Offset(500, 400));
      await tester.pumpAndSettle();
      expect(find.byType(ChatSearchPanel), findsNothing);
      expect(find.byType(ChatSearchStrip), findsNothing);
      expect(find.byType(ChatSidePanelTabs), findsNothing);
    });
  });

  testWidgets('search narrows the list', (tester) async {
    await pumpChat(tester);

    await tester.enterText(find.byType(TextField).first, 'dyn');
    await tester.pumpAndSettle();

    expect(find.text('Dyno'), findsOneWidget);
    expect(find.text('VN Mobile Team'), findsNothing);
  });

  testWidgets('↓ picks a search result and Enter opens it', (tester) async {
    await pumpChat(tester);
    // Both chats match: VN Mobile Team, then Dyno.
    await tester.enterText(find.byType(TextField).first, 'n');
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(repo.calls, contains('refresh 31&40'));
    expect(repo.calls, isNot(contains('refresh g1')));
  });

  testWidgets('the search box keeps its height with or without text', (
    tester,
  ) async {
    await pumpChat(tester);
    final box = find.byType(TextField).first;
    final empty = tester.getSize(box).height;

    await tester.enterText(box, 'dyn');
    await tester.pumpAndSettle();

    // The toolbar control height (sizes.controlMd).
    expect(empty, greaterThanOrEqualTo(32));
    expect(tester.getSize(box).height, empty);
  });

  testWidgets('a rebuilt chat list shows the search it filters by', (
    tester,
  ) async {
    // Coming back from the board builds the list anew while the search is
    // still set: the box must show the text still filtering it.
    await pumpChat(tester, search: 'dyn');

    expect(find.widgetWithText(TextField, 'dyn'), findsOneWidget);
    expect(find.text('VN Mobile Team'), findsNothing);
  });

  testWidgets('opening a chat refreshes it, marks it read, shows messages', (
    tester,
  ) async {
    await pumpChat(tester);
    await openTeamChat(tester);

    expect(repo.calls, containsAllInOrder(['refresh g1', 'read g1']));
    expect(find.text('xin chào', findRichText: true), findsOneWidget);
    expect(find.text('hi @Thanh', findRichText: true), findsWidgets);
    expect(find.text('Dyno'), findsWidgets, reason: 'sender shown in groups');
  });

  testWidgets('switching chats keeps the background, not the message list', (
    tester,
  ) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    final background = tester.renderObject(find.byType(ChatBackground));
    final list = tester.state(find.byType(MessageList));

    // The chat list comes first in the tree, before the open thread.
    await tester.tap(find.text('Dyno').first);
    await tester.pumpAndSettle();

    expect(
      tester.renderObject(find.byType(ChatBackground)),
      same(background),
      reason: 'not built and painted again on every switch',
    );
    expect(tester.state(find.byType(MessageList)), isNot(same(list)));
  });

  testWidgets('switching chats fades the messages in, not the header or '
      'the input', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    await tester.tap(find.text('Dyno').first);
    // Mid-way through the switch.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    bool fading(Finder f) => find
        .ancestor(of: f, matching: find.byType(AppEntrance))
        .evaluate()
        .isNotEmpty;
    expect(fading(find.byType(MessageList)), isTrue);
    expect(fading(find.byType(ChatThreadHeader)), isFalse);
    expect(fading(find.byType(ChatComposer)), isFalse);
    await tester.pumpAndSettle();
  });

  testWidgets('mute in the chat info mutes this chat, not every notification', (
    tester,
  ) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    await openInfoTab(tester);

    await tester.tap(find.text('Mute'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('mute g1 true'));
  });

  testWidgets('the side panel rests beside the chat on its info, which the '
      'title opens too, until another tab is picked', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    expect(find.byType(ChatInfoPanel), findsOneWidget, reason: 'room beside');

    await tester.tap(find.text('Work'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dyno').first);
    await tester.pumpAndSettle();
    expect(find.byType(ChatWorkPanel), findsOneWidget, reason: 'last picked');
    await openTeamChat(tester);

    await pumpChat(tester, size: const Size(900, 700));
    expect(find.byType(ChatSidePanelTabs), findsNothing, reason: 'no room');

    await tester.tap(
      find.descendant(
        of: find.byType(ChatThreadHeader),
        matching: find.text('VN Mobile Team'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ChatInfoPanel), findsOneWidget);
  });

  testWidgets('a panel hidden in one chat stays hidden in the others', (
    tester,
  ) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    await openInfoTab(tester);
    expect(find.byType(ChatInfoPanel), findsOneWidget);

    await tester.tap(find.text('Dyno').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ChatPanelToggle));
    await tester.pumpAndSettle();
    expect(find.byType(ChatSidePanelTabs), findsNothing);

    await openTeamChat(tester);
    expect(find.byType(ChatSidePanelTabs), findsNothing);
  });

  testWidgets('without room, a panel slides over the messages', (tester) async {
    await pumpChat(tester, size: const Size(1000, 700));
    await openTeamChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    container
        .read(chatSidePanelProvider((accountId: 'acc', chatGid: 'g1')).notifier)
        .state = ChatSidePanel
        .files;
    await tester.pumpAndSettle();

    // The messages keep their width; the panel is drawn over them.
    expect(find.byType(ChatFilesPanel), findsOneWidget);
    expect(tester.getSize(find.byType(MessageList)).width, greaterThan(500));

    await tester.tapAt(const Offset(500, 400));
    await tester.pumpAndSettle();
    expect(find.byType(ChatFilesPanel), findsNothing);
  });

  testWidgets('a panel keeps its place when the window gets too narrow to '
      'have it beside the chat', (tester) async {
    await pumpChat(tester, size: const Size(1500, 700));
    await openTeamChat(tester);
    ProviderScope.containerOf(tester.element(find.byType(ChatPage)))
        .read(chatSidePanelProvider((accountId: 'acc', chatGid: 'g1')).notifier)
        .state = ChatSidePanel
        .files;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Links'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No links'), findsOneWidget);

    tester.view.physicalSize =
        const Size(1000, 700) * tester.view.devicePixelRatio;
    await tester.pumpAndSettle();
    expect(find.textContaining('No links'), findsOneWidget);
  });

  testWidgets('without room, opening and closing a panel keeps the message '
      'list (its scroll and jumps)', (tester) async {
    await pumpChat(tester, size: const Size(1000, 700));
    await openTeamChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    final list = tester.state(find.byType(MessageList));

    container
        .read(chatSidePanelProvider((accountId: 'acc', chatGid: 'g1')).notifier)
        .state = ChatSidePanel
        .files;
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(MessageList)), same(list));

    await tester.tapAt(const Offset(500, 400));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(MessageList)), same(list));
  });

  testWidgets('without room, "View original" on a pin closes the pinned '
      'panel and jumps to the message', (tester) async {
    repo.pinned = const [502];
    await pumpChat(tester, size: const Size(1000, 700));
    await openTeamChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const thread = (accountId: 'acc', chatGid: 'g1');
    final highlighted = <int?>[];
    container.listen(
      chatHighlightedMessageProvider(thread),
      (_, id) => highlighted.add(id),
    );
    container.read(chatSidePanelProvider(thread).notifier).state =
        ChatSidePanel.pinned;
    await tester.pumpAndSettle();
    final list = tester.state(find.byType(MessageList));

    await tester.tap(
      find.descendant(
        of: find.byType(PinnedMessagesPanel),
        matching: find.byTooltip('View in chat'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(PinnedMessagesPanel), findsNothing);
    expect(tester.state(find.byType(MessageList)), same(list));
    expect(highlighted, contains(502));
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('the chat info lists the group\'s members', (tester) async {
    repo.memberIds = const [31, 40];
    await pumpChat(tester);
    await openTeamChat(tester);
    await openInfoTab(tester);

    expect(find.byType(ChatInfoMembers), findsOneWidget);
    expect(find.byType(ChatMemberRow, skipOffstage: false), findsNothing);

    // The card leads to everyone, in the panel's place, and back again.
    await tester.tap(find.byType(ChatFaceStack));
    await tester.pump();
    expect(find.byType(ChatMemberRow), findsNWidgets(2));
    expect(find.byType(ChatInfoMembers), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byType(ChatMemberRow), findsNothing);
    expect(find.byType(ChatInfoMembers), findsOneWidget);
  });

  testWidgets('a jump asked before the chat opens (a notification tap) '
      'is taken once the chat shows', (tester) async {
    await pumpChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const thread = (accountId: 'acc', chatGid: 'g1');
    container.read(chatJumpRequestProvider(thread).notifier).state = 502;
    final highlighted = <int?>[];
    container.listen(
      chatHighlightedMessageProvider(thread),
      (_, id) => highlighted.add(id),
    );

    await openTeamChat(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(container.read(chatJumpRequestProvider(thread)), isNull);
    expect(highlighted, contains(502));
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('a jump far back shows a window around the message, and the '
      'latest-messages button leaves it', (tester) async {
    await pumpChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const thread = (accountId: 'acc', chatGid: 'g1');
    await openTeamChat(tester);
    expect(find.text('the very first message'), findsNothing);

    container.read(chatJumpRequestProvider(thread).notifier).state = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(repo.calls, contains('around 1'));
    expect(
      container.read(chatMessageWindowProvider(thread)),
      isA<AroundWindow>(),
    );
    expect(find.text('the very first message'), findsOneWidget);
    // The newest messages are not part of the window.
    expect(find.text('xin chào'), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 3));

    await tester.tap(find.byType(ScrollToLatestButton));
    await tester.pumpAndSettle();

    expect(
      container.read(chatMessageWindowProvider(thread)),
      isA<LiveWindow>(),
    );
    expect(find.text('xin chào'), findsOneWidget);
    expect(find.text('the very first message'), findsNothing);
  });

  testWidgets('dragging the scrollbar to the bottom of a jump window loads '
      'one newer page, not every page up to the latest', (tester) async {
    repo.longChat = 1000;
    await pumpChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const thread = (accountId: 'acc', chatGid: 'g1');
    await openTeamChat(tester);
    container.read(chatJumpRequestProvider(thread).notifier).state = 300;
    await tester.pump();
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      container.read(chatMessageWindowProvider(thread)),
      isA<AroundWindow>(),
    );
    repo.calls.clear();

    final list = find.byType(MessageList);
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position;
    // A held mouse (on the scrollbar thumb) drags the list to the bottom.
    final mouse = await tester.startGesture(
      tester.getCenter(list),
      kind: PointerDeviceKind.mouse,
    );
    scroll.jumpTo(0);
    await tester.pump();
    // The newest row of the window, at the bottom: where it is read.
    final read = find.textContaining('message 325');
    final readAt = tester.getTopLeft(read);
    await mouse.up();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      // Not one frame shows it pushed away by the rows added below it.
      expect(tester.getTopLeft(read), readAt, reason: 'frame $i');
    }

    final newer = repo.calls.where((c) => c.startsWith('newer')).toList();
    expect(newer, hasLength(1), reason: '$newer');
    expect(find.textContaining('message 326'), findsOneWidget);
  });

  group('the messages go on behind the input', () {
    Rect list(WidgetTester tester) => tester.getRect(find.byType(MessageList));
    Rect box(WidgetTester tester) =>
        tester.getRect(find.byType(ChatComposerBox));

    Finder row(bool Function(ChatMessage message) of) =>
        find.byWidgetPredicate((w) {
          final item = w is MessageListItem ? w.item : null;
          return item is ChatMessage && of(item);
        });

    testWidgets('past its rounded top, and the last one rests above it, also '
        'as it grows', (tester) async {
      await pumpChat(tester);
      await openTeamChat(tester);
      for (final text in ['', 'one\ntwo\nthree\nfour']) {
        await tester.enterText(find.byType(ChatComposerField), text);
        await tester.pumpAndSettle();
        expect(list(tester).bottom - box(tester).top, 24, reason: text);
        final newest = tester.getRect(row((m) => m.gid == 'm3'));
        expect(box(tester).top - newest.bottom, 22, reason: text);
      }
    });

    testWidgets('but a file let go over the input is not dropped on them', (
      tester,
    ) async {
      await pumpChat(tester);
      await openTeamChat(tester);
      final [messages, input] = [
        for (final target in find.byType(FileDropTarget).evaluate())
          tester.getRect(find.byWidget(target.widget)),
      ];
      expect(messages.bottom, input.top);
      expect(list(tester).bottom, greaterThan(input.top));
    });

    testWidgets('a message jumped to is centred in what shows', (tester) async {
      repo.longChat = 1000;
      await pumpChat(tester);
      await openTeamChat(tester);
      ProviderScope.containerOf(tester.element(find.byType(ChatPage)))
              .read(
                chatJumpRequestProvider((
                  accountId: 'acc',
                  chatGid: 'g1',
                )).notifier,
              )
              .state =
          300;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      final seen = (list(tester).top + box(tester).top - 6) / 2;
      expect(
        tester.getRect(row((m) => m.serverId == 300)).center.dy,
        moreOrLessEquals(seen, epsilon: 2),
      );
      final button = tester.getRect(find.byType(ScrollToLatestButton));
      expect(button.bottom, lessThan(box(tester).top));
      // The row stays marked for a while.
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('⌘F', () {
    final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

    Future<void> find_(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
    }

    bool focusedIn(Finder finder) {
      final context = FocusManager.instance.primaryFocus?.context;
      if (context == null) return false;
      var inside = false;
      context.visitAncestorElements((e) {
        inside = finder.evaluate().contains(e);
        return !inside;
      });
      return inside;
    }

    Finder composerField() => find.descendant(
      of: find.byType(ChatComposerField).last,
      matching: find.byType(TextField),
    );

    testWidgets('from the message input, searches the open chat', (
      tester,
    ) async {
      await pumpChat(tester);
      await openTeamChat(tester);
      await tester.tap(composerField());
      await tester.pump();
      expect(find.byType(ChatSearchPanel), findsNothing);

      await find_(tester);
      expect(find.byType(ChatSearchPanel), findsOneWidget);
      expect(focusedIn(find.byType(ChatSearchPanel)), isTrue);

      // Back in the input, again: the search stays, the caret goes back.
      await tester.tap(composerField());
      await tester.pump();
      expect(focusedIn(find.byType(ChatSearchPanel)), isFalse);
      await find_(tester);
      expect(find.byType(ChatSearchPanel), findsOneWidget);
      expect(focusedIn(find.byType(ChatSearchPanel)), isTrue);
    }, variant: mac);

    testWidgets('with no chat open, puts the caret in the list search', (
      tester,
    ) async {
      await pumpChat(tester);
      expect(focusedIn(find.byType(ChatSearchField)), isFalse);

      await find_(tester);
      expect(focusedIn(find.byType(ChatSearchField)), isTrue);
    }, variant: mac);

    testWidgets('leaves a dialog over the chat (the image viewer) alone', (
      tester,
    ) async {
      await pumpChat(tester);
      await openTeamChat(tester);
      unawaited(
        showDialog<void>(
          context: tester.element(find.byType(ChatPage)),
          builder: (_) => const AlertDialog(content: Text('Over the chat')),
        ),
      );
      await tester.pumpAndSettle();

      await find_(tester);
      expect(find.byType(ChatSearchPanel), findsNothing);
      expect(find.text('Over the chat'), findsOneWidget);
    }, variant: mac);

    testWidgets('does nothing while the chat is not on screen', (tester) async {
      await pumpChat(tester, onScreen: false);
      await find_(tester);
      expect(focusedIn(find.byType(ChatSearchField)), isFalse);
    }, variant: mac);
  });

  testWidgets('⌘⇧X in the message input turns Markdown on', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    final composer = find.byType(ChatComposerField).last;
    await tester.tap(
      find.descendant(of: composer, matching: find.byType(TextField)),
    );
    await tester.pump();
    expect(tester.widget<ChatComposerField>(composer).markdown, isFalse);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyX);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ChatComposerField>(find.byType(ChatComposerField).last)
          .markdown,
      isTrue,
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('Enter sends, Shift+Enter does not', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    final composer = find.byType(ChatComposerField).last;
    await tester.tap(
      find.descendant(of: composer, matching: find.byType(TextField)),
    );
    tester
        .widget<ChatComposerField>(composer)
        .controller
        .insertText('first line');
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(repo.calls.where((c) => c.startsWith('send')), isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(repo.calls, contains('send g1 first line'));
  });

  testWidgets('each chat keeps its unsent text and files until sent', (
    tester,
  ) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    ChatComposerController field() => tester
        .widget<ChatComposerField>(find.byType(ChatComposerField).last)
        .controller;
    field().insertText('draft for the team');
    await tester.pump();
    // A pasted or dropped image waits in the input until sent.
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const team = (accountId: 'acc', chatGid: 'g1');
    final image = (name: 'pasted-1.png', bytes: Uint8List.fromList([1, 2]));
    container.read(chatStagedFilesProvider(team).notifier).state = [image];
    await tester.pumpAndSettle();
    expect(waitingFiles, findsOneWidget);

    await tester.tap(find.text('Dyno').first);
    await tester.pumpAndSettle();
    expect(waitingFiles, findsNothing);
    expect(field().isBlank, isTrue, reason: 'the other chat has its own');

    await openTeamChat(tester);
    expect(waitingFiles, findsOneWidget);
    expect(container.read(chatStagedFilesProvider(team)), [image]);
    container.read(chatStagedFilesProvider(team).notifier).state = const [];
    await tester.pumpAndSettle();
    expect(field().plainText, 'draft for the team');

    await tester.tap(
      find.descendant(
        of: find.byType(ChatComposerField).last,
        matching: find.byType(TextField),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(repo.calls, contains('send g1 draft for the team'));
    await tester.tap(find.text('Dyno').first);
    await tester.pumpAndSettle();
    await openTeamChat(tester);
    expect(field().isBlank, isTrue, reason: 'sending empties the draft');
  });

  testWidgets('a pasted image waits in the input and stays with its '
      'chat', (tester) async {
    final image = Uint8List.fromList([1, 2, 3]);
    clipboard = () async => [(name: 'pasted-1.png', bytes: image)];
    await pumpChat(tester);
    await openTeamChat(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(ChatComposerField).last,
        matching: find.byType(TextField),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();

    expect(waitingFiles, findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const team = (accountId: 'acc', chatGid: 'g1');
    final held = container.read(chatStagedFilesProvider(team));
    expect(held.single.name, startsWith('pasted-'));
    expect(held.single.bytes, image);

    await tester.tap(find.text('Dyno').first);
    await tester.pumpAndSettle();
    expect(waitingFiles, findsNothing);
    await openTeamChat(tester);
    expect(waitingFiles, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(container.read(chatStagedFilesProvider(team)), isEmpty);
    expect(repo.calls.where((c) => c.startsWith('send')), isEmpty);
  });

  testWidgets('files go out before the text, and the text is the reply', (
    tester,
  ) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ChatPage)),
    );
    const team = (accountId: 'acc', chatGid: 'g1');
    final image = (name: 'a.png', bytes: Uint8List.fromList([1]));
    final answered = ChatMessage(
      accountId: 'acc',
      gid: 'm1',
      chatGid: 'g1',
      senderId: 31,
      sentAt: DateTime(2026),
      content: const MessageContent.text('which one?'),
      isMine: false,
      serverId: 77,
    );

    Future<List<String>> sendWith(String text) async {
      repo.calls.clear();
      container.read(chatReplyDraftProvider(team).notifier).state = answered;
      container.read(chatStagedFilesProvider(team).notifier).state = [image];
      await tester.pumpAndSettle();
      final field = find.byType(ChatComposerField).last;
      await tester.tap(
        find.descendant(of: field, matching: find.byType(TextField)),
      );
      if (text.isNotEmpty) {
        tester.widget<ChatComposerField>(field).controller.insertText(text);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      return [
        for (final c in repo.calls)
          if (!c.startsWith('typing') && !c.startsWith('read')) c,
      ];
    }

    expect(await sendWith('this one'), [
      'file g1 a.png',
      'send g1 this one',
      'answers 77',
    ]);
    expect(container.read(chatStagedFilesProvider(team)), isEmpty);
    expect(container.read(chatReplyDraftProvider(team)), isNull);

    // With no words, the file is the reply.
    expect(await sendWith(''), ['file g1 a.png', 'answers 77']);
  });

  testWidgets('typing is announced, and sending ends it', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);
    final composer = find.byType(ChatComposerField).last;
    await tester.tap(
      find.descendant(of: composer, matching: find.byType(TextField)),
    );
    tester.widget<ChatComposerField>(composer).controller.insertText('hel');
    await tester.pump();
    expect(repo.calls, contains('typing g1 true'));
    expect(repo.calls, isNot(contains('typing g1 false')));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(repo.calls, contains('typing g1 false'));
  });

  testWidgets('shows who is typing until it lapses', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);

    repo.typingSignals
      ..add(const ChatTypingSignal(chatGid: 'g1', userId: 31, typing: true))
      ..add(const ChatTypingSignal(chatGid: '31&40', userId: 31, typing: true));
    // Let the bubble open: until then its row has no height.
    await tester.pump();
    await tester.pump(AppMotion.slow);
    // A bubble under the newest message and the group's row name them; the
    // one-to-one row just says "typing…".
    expect(find.byType(ChatTypingBubble), findsOneWidget);
    expect(find.byTooltip('Dyno is typing…'), findsOneWidget);
    expect(find.text('Dyno is typing…'), findsNWidgets(2));
    expect(find.text('typing…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    // Let the bubble close and the row fade back.
    await tester.pumpAndSettle();
    expect(find.byTooltip('Dyno is typing…'), findsNothing);
    expect(find.text('Dyno is typing…'), findsNothing);
    expect(find.text('typing…'), findsNothing);
  });

  testWidgets('the debug button pretends someone is typing', (tester) async {
    await pumpChat(tester, typingDebugButton: true);
    const tip = 'Debug: simulate someone typing in this chat';
    expect(find.byTooltip(tip), findsNothing, reason: 'no chat open yet');
    await openTeamChat(tester);

    await tester.tap(find.byTooltip(tip));
    await tester.pump();
    await tester.pump(AppMotion.slow);
    expect(find.byTooltip('Dyno is typing…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Dyno is typing…'), findsNothing);
  });

  testWidgets('the like button sends a large emoji, not text', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);

    await tester.tap(find.byTooltip('Send a like'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('emoji g1 :thumbsup:'));
    expect(repo.calls.where((c) => c.startsWith('send')), isEmpty);
  });

  testWidgets('a failed message can be retried', (tester) async {
    await pumpChat(tester);
    await openTeamChat(tester);

    expect(find.text('Not sent'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repo.calls, contains('retry m3'));
  });

  group('an untrusted chat server certificate', () {
    setUp(
      () => repo.status = const ChatConnectionStatus.needsTrust(
        host: 'zentao.example',
        fingerprint: 'AE:C6:E8',
        subject: '/C=CN/CN=cnezsoft',
        issuer: '/C=CN/CN=cnezsoft',
      ),
    );

    testWidgets('opening chat asks at once, and trusting connects', (
      tester,
    ) async {
      await pumpChat(tester);

      expect(find.text('Confirm the chat server'), findsOneWidget);
      expect(find.text('Why am I asked?'), findsOneWidget);
      expect(find.text('AE:C6:E8'), findsOneWidget);
      expect(find.text('cnezsoft'), findsNWidgets(2), reason: 'to and by');

      await tester.tap(find.text('Trust and connect'));
      await tester.pumpAndSettle();
      expect(repo.calls, contains('trust AE:C6:E8'));
      expect(find.text('AE:C6:E8'), findsNothing, reason: 'dialog closed');
    });

    testWidgets('chat stays gated until it is trusted, with a way back', (
      tester,
    ) async {
      await pumpChat(tester);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      // No empty list and thread behind it: chat cannot connect yet.
      expect(find.text('VN Mobile Team'), findsNothing);
      expect(
        find.text('Confirm the chat server to start chatting'),
        findsOneWidget,
      );
      expect(find.text('Confirm the chat server'), findsNothing);

      await tester.tap(find.text('Review certificate'));
      await tester.pumpAndSettle();
      expect(find.text('Confirm the chat server'), findsOneWidget);
    });
  });

  testWidgets('the debug preview shows the check but never pins its '
      'made-up certificate', (tester) async {
    await pumpChat(tester, previewTrust: true);
    expect(find.text('Confirm the chat server'), findsOneWidget);

    await tester.tap(find.text('Trust and connect'));
    await tester.pumpAndSettle();
    expect(repo.calls.where((c) => c.startsWith('trust')), isEmpty);
    // The preview is over: the real (online) chat is back.
    expect(find.text('VN Mobile Team'), findsOneWidget);
  });

  testWidgets('being kicked explains why and offers to reconnect', (
    tester,
  ) async {
    repo.status = const ChatConnectionStatus.signedOut(
      message: 'x',
      kicked: true,
    );
    await pumpChat(tester);

    expect(find.textContaining('signed in somewhere else'), findsOneWidget);
    await tester.tap(find.text('Connect'));
    await tester.pumpAndSettle();
    expect(repo.calls, contains('connect'));
  });
}
