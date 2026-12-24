import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_palette.dart';
import '../theme/app_radii.dart';
import '../theme/fonts.dart';
import '../util/translation_languages.dart';
import 'chat_appearance.dart';
import 'chat_privacy.dart';
import 'link_preview_mode.dart';
import 'pinned_execution.dart';

/// How the ticket detail panel arranges its body.
enum DetailLayout { twoPane, document }

/// How the ZenTao task and bug boards lay out their tickets.
enum BoardLayout { board, table }

/// How a concrete timestamp (older than an hour) renders its date part.
enum DateDisplayFormat { iso, dmy, long }

/// Default width (logical px) of the left sidebar, matching the historical
/// fixed width before it became drag-resizable.
const double kSidebarWidthDefault = 290.0;

/// App-wide appearance + language settings, persisted to drift (see `main`).
/// [AppSettings.chatWallpaper] values: the plain app background (also what
/// an empty value — the pre-pattern-default setting — means) and the doodle
/// pattern (the default); anything else is the path of an image.
/// The chat text sizes offered: small, default, large, extra large.
const List<double> kChatTextScales = [0.9, 1.0, 1.15, 1.3];

/// How many mini apps may keep running at once: the choices offered, and the
/// default.
const List<int> kMiniAppLiveLimits = [3, 5, 8];
const int kMiniAppLiveLimitDefault = 5;

const kChatWallpaperPlain = 'none';
const kChatWallpaperPattern = 'pattern';

@immutable
class AppSettings {
  const AppSettings({
    this.variant = AppThemeVariant.light,
    this.themeFollowsSystem = false,
    this.surface = SurfaceStyle.outline,
    this.density = AppDensity.comfortable,
    this.detailLayout = DetailLayout.twoPane,
    this.boardLayout = BoardLayout.board,
    this.dateFormat = DateDisplayFormat.iso,
    this.companyTint = false,
    this.locale = const Locale('en'),
    this.translationLang = kDefaultTranslationLang,
    this.translationModel = '',
    this.fontFamily = kVietnamFont,
    this.componentRadius = kComponentRadiusDefault,
    this.accentColorValue,
    this.docsReaderBrightness,
    this.pinnedProjects = const <String>{},
    this.pinnedExecutions = const <PinnedExecution>[],
    this.sidebarWidth = kSidebarWidthDefault,
    this.tableColumnWidths = const <String, double>{},
    this.viewModes = const <String, String>{},
    this.chatAppearance = ChatAppearance.worknexus,
    this.chatPrimaryBubbles = false,
    this.chatWallpaper = kChatWallpaperPattern,
    this.chatWallpaperDim = 0.2,
    this.chatSendMarkdown = false,
    this.chatNotifications = true,
    this.chatNotifyWhileViewing = true,
    this.chatSendTypingStatus = true,
    this.chatPrivacy = const ChatPrivacy(),
    this.chatLocalApi = false,
    this.chatReactions = false,
    this.chatStickerSuggestions = true,
    this.chatLinkPreviews = LinkPreviewMode.full,
    this.chatCacheLimitMb = 2048,
    this.chatAutoDownloadVideos = true,
    this.chatAutoDownloadVideoMb = 20,
    this.chatTextScale = 1.0,
    this.miniAppLiveLimit = kMiniAppLiveLimitDefault,
    this.miniAppNotifyInBackground = true,
  });

  /// The theme picked by hand; also the light/dark pair's fallback.
  final AppThemeVariant variant;

  /// Light or dark with the OS instead of [variant].
  final bool themeFollowsSystem;
  final SurfaceStyle surface;
  final AppDensity density;
  final DetailLayout detailLayout;

  /// Whether the ZenTao boards open as kanban columns or as a table.
  final BoardLayout boardLayout;

  /// How concrete timestamps render their date part across the app.
  final DateDisplayFormat dateFormat;
  final bool companyTint;
  final Locale locale;

  /// Target language a ticket is machine-translated into.
  final String translationLang;

  /// The model OpenCode translates with; empty means default model.
  final String translationModel;

  /// Pinned ZenTao project keys (`"accountId:productId"`).
  final Set<String> pinnedProjects;

  /// Pinned ZenTao executions surfaced alongside pinned projects.
  final List<PinnedExecution> pinnedExecutions;

  /// Width (logical px) of the left sidebar, adjustable by dragging its right
  /// edge. Persisted so the chosen width survives restarts.
  final double sidebarWidth;

  /// Widths (logical px) the ticket tables' columns were dragged to, keyed
  /// `"<table>.<column>"`; a column missing here keeps its default width.
  final Map<String, double> tableColumnWidths;

  /// The view mode (Board / List…) last picked per tool section, keyed by
  /// section id (`zentao.tasks`), so a section opens the way it was left.
  final Map<String, String> viewModes;

  /// The user-chosen app primary/accent color (ARGB int), or `null` to use the
  /// active theme variant's built-in accent.
  final int? accentColorValue;

  /// The light / dark look the user set for the ZenTao Docs reader, or null
  /// to follow the app's theme.
  final Brightness? docsReaderBrightness;

  /// The UI font family (a bundled or system family name). Monospace text
  /// (code / ids) always stays on [kMonoFont] regardless of this.
  final String fontFamily;

  /// User-chosen corner radius (logical px) for design-system components, driven
  /// by the settings slider. Clamped to [kComponentRadiusMin]..[kComponentRadiusMax].
  final double componentRadius;

  /// Message layout style of the chat view.
  final ChatAppearance chatAppearance;

  /// Send chat messages as Markdown (xxd `text`) instead of plain text.
  /// Own bubbles in Telegram/Zalo/ZenTao/WeChat styles use the accent.
  final bool chatPrimaryBubbles;

  /// The chat background, shared by every chat style: '' or
  /// [kChatWallpaperPlain] = the plain app background, [kChatWallpaperPattern]
  /// = the doodle pattern, otherwise the path of a wallpaper image.
  final String chatWallpaper;

  /// How much a wallpaper image is darkened (0–1).
  final double chatWallpaperDim;
  final bool chatSendMarkdown;

  /// Show a desktop notification for new chat messages.
  final bool chatNotifications;

  /// Notify even for the chat already open in the focused window.
  final bool chatNotifyWhileViewing;

  /// Tell chat peers while the user is typing to them.
  final bool chatSendTypingStatus;

  /// Blurring chats on screen; see [ChatPrivacy].
  final ChatPrivacy chatPrivacy;

  /// Let local tools (an AI assistant's MCP server) send chat messages
  /// through this app's session, over a localhost endpoint.
  final bool chatLocalApi;

  /// Read a reply that is just an emoji as a reaction: a chip under the
  /// message it answers, with a React action to add one. Off, such a reply
  /// is a message like any other, as the official client shows it.
  final bool chatReactions;

  /// Suggest stickers over the composer: for what is being typed, and to
  /// answer someone else's newest message while nothing is typed.
  final bool chatStickerSuggestions;

  /// What the chat shows under a message for its links.
  final LinkPreviewMode chatLinkPreviews;

  /// Most disk space downloaded chat attachments may use, in MB.
  final int chatCacheLimitMb;

  /// Chat videos up to [chatAutoDownloadVideoMb] MB download on their own —
  /// for their preview frame and instant playback; larger ones (or all,
  /// when off) wait for a click.
  final bool chatAutoDownloadVideos;
  final int chatAutoDownloadVideoMb;

  /// How much the chat's text is scaled — messages, composer, threads
  /// (1.0: as designed). See [kChatTextScales].
  final double chatTextScale;

  /// How many mini apps keep running at once; past that the one left longest
  /// ago closes, and reopens on the page it was on. See [kMiniAppLiveLimits].
  final int miniAppLiveLimit;

  /// Whether a mini app allowed to notify keeps running off screen (so its
  /// notifications still arrive); off, every hidden one is suspended.
  final bool miniAppNotifyInBackground;

  AppSettings copyWith({
    AppThemeVariant? variant,
    bool? themeFollowsSystem,
    SurfaceStyle? surface,
    AppDensity? density,
    DetailLayout? detailLayout,
    BoardLayout? boardLayout,
    DateDisplayFormat? dateFormat,
    bool? companyTint,
    Locale? locale,
    String? translationLang,
    String? translationModel,
    String? fontFamily,
    double? componentRadius,
    Set<String>? pinnedProjects,
    List<PinnedExecution>? pinnedExecutions,
    double? sidebarWidth,
    Map<String, double>? tableColumnWidths,
    Map<String, String>? viewModes,
    ChatAppearance? chatAppearance,
    bool? chatPrimaryBubbles,
    String? chatWallpaper,
    double? chatWallpaperDim,
    bool? chatSendMarkdown,
    bool? chatNotifications,
    bool? chatNotifyWhileViewing,
    bool? chatSendTypingStatus,
    ChatPrivacy? chatPrivacy,
    bool? chatLocalApi,
    bool? chatReactions,
    bool? chatStickerSuggestions,
    LinkPreviewMode? chatLinkPreviews,
    int? chatCacheLimitMb,
    bool? chatAutoDownloadVideos,
    int? chatAutoDownloadVideoMb,
    double? chatTextScale,
    int? miniAppLiveLimit,
    bool? miniAppNotifyInBackground,
    // Sentinel so `null` can be passed explicitly to reset to the theme accent.
    Object? accentColorValue = _unset,
    // Sentinel too: `null` sets the Docs reader back to following the app.
    Object? docsReaderBrightness = _unset,
  }) {
    return AppSettings(
      variant: variant ?? this.variant,
      themeFollowsSystem: themeFollowsSystem ?? this.themeFollowsSystem,
      surface: surface ?? this.surface,
      density: density ?? this.density,
      detailLayout: detailLayout ?? this.detailLayout,
      boardLayout: boardLayout ?? this.boardLayout,
      dateFormat: dateFormat ?? this.dateFormat,
      companyTint: companyTint ?? this.companyTint,
      locale: locale ?? this.locale,
      translationLang: translationLang ?? this.translationLang,
      translationModel: translationModel ?? this.translationModel,
      fontFamily: fontFamily ?? this.fontFamily,
      componentRadius: componentRadius ?? this.componentRadius,
      pinnedProjects: pinnedProjects ?? this.pinnedProjects,
      pinnedExecutions: pinnedExecutions ?? this.pinnedExecutions,
      sidebarWidth: sidebarWidth ?? this.sidebarWidth,
      tableColumnWidths: tableColumnWidths ?? this.tableColumnWidths,
      viewModes: viewModes ?? this.viewModes,
      chatAppearance: chatAppearance ?? this.chatAppearance,
      chatPrimaryBubbles: chatPrimaryBubbles ?? this.chatPrimaryBubbles,
      chatWallpaper: chatWallpaper ?? this.chatWallpaper,
      chatWallpaperDim: chatWallpaperDim ?? this.chatWallpaperDim,
      chatSendMarkdown: chatSendMarkdown ?? this.chatSendMarkdown,
      chatNotifications: chatNotifications ?? this.chatNotifications,
      chatNotifyWhileViewing:
          chatNotifyWhileViewing ?? this.chatNotifyWhileViewing,
      chatSendTypingStatus: chatSendTypingStatus ?? this.chatSendTypingStatus,
      chatPrivacy: chatPrivacy ?? this.chatPrivacy,
      chatLocalApi: chatLocalApi ?? this.chatLocalApi,
      chatReactions: chatReactions ?? this.chatReactions,
      chatStickerSuggestions:
          chatStickerSuggestions ?? this.chatStickerSuggestions,
      chatLinkPreviews: chatLinkPreviews ?? this.chatLinkPreviews,
      chatCacheLimitMb: chatCacheLimitMb ?? this.chatCacheLimitMb,
      chatAutoDownloadVideos:
          chatAutoDownloadVideos ?? this.chatAutoDownloadVideos,
      chatAutoDownloadVideoMb:
          chatAutoDownloadVideoMb ?? this.chatAutoDownloadVideoMb,
      chatTextScale: chatTextScale ?? this.chatTextScale,
      miniAppLiveLimit: miniAppLiveLimit ?? this.miniAppLiveLimit,
      miniAppNotifyInBackground:
          miniAppNotifyInBackground ?? this.miniAppNotifyInBackground,
      accentColorValue: identical(accentColorValue, _unset)
          ? this.accentColorValue
          : accentColorValue as int?,
      docsReaderBrightness: identical(docsReaderBrightness, _unset)
          ? this.docsReaderBrightness
          : docsReaderBrightness as Brightness?,
    );
  }
}

/// Sentinel marking "argument not passed" in [AppSettings.copyWith], so a real
/// `null` can distinguish "reset to theme accent".
const Object _unset = Object();

/// The selectable UI fonts. Geist Mono is served via `google_fonts`; Be
/// Vietnam Pro / Poppins / Space Grotesk / Space Mono are bundled in
/// `assets/fonts/`; the rest are standard macOS system families (rendered via the platform font
/// manager, with a fallback to the bundled sans if unavailable).
const List<String> kFontChoices = <String>[
  kSystemFont,
  kVietnamFont, // Be Vietnam Pro (default, bundled)
  kPoppinsFont, // Poppins (bundled; Vietnamese letters fall back)
  kSansFont, // Space Grotesk (bundled)
  'Helvetica Neue',
  'Avenir Next',
  'Georgia',
  kMonoFont, // Space Mono (bundled)
  kGeistMonoFont, // Geist Mono (via google_fonts)
];

/// Signature for persisting a settings change (drift-backed in `main`).
typedef SettingsPersist = void Function(AppSettings settings);

/// The settings to start with — first-run defaults here, overridden in `main`
/// with the values loaded from drift so the app opens in the user's last theme.
final initialAppSettingsProvider = Provider<AppSettings>(
  (ref) => const AppSettings(),
);

/// Writes a settings change to storage. No-op by default (tests / demos);
/// overridden in `main` to persist to drift.
final settingsPersistProvider = Provider<SettingsPersist>((ref) => (_) {});

/// Holds the current [AppSettings] and exposes intent methods for the UI. Seeds
/// from [initialAppSettingsProvider] and persists every change via
/// [settingsPersistProvider], so preferences survive restarts.
class AppSettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialAppSettingsProvider);

  void _set(AppSettings next) {
    state = next;
    ref.read(settingsPersistProvider)(next);
  }

  /// Picking a theme by hand stops following the OS.
  void setVariant(AppThemeVariant v) =>
      _set(state.copyWith(variant: v, themeFollowsSystem: false));
  void setThemeFollowsSystem() =>
      _set(state.copyWith(themeFollowsSystem: true));
  void setSurface(SurfaceStyle s) => _set(state.copyWith(surface: s));
  void setDensity(AppDensity d) => _set(state.copyWith(density: d));
  void setDetailLayout(DetailLayout l) => _set(state.copyWith(detailLayout: l));
  void setBoardLayout(BoardLayout l) => _set(state.copyWith(boardLayout: l));
  void setDateFormat(DateDisplayFormat f) =>
      _set(state.copyWith(dateFormat: f));
  void setCompanyTint(bool on) => _set(state.copyWith(companyTint: on));
  void setLocale(Locale l) => _set(state.copyWith(locale: l));
  void setTranslationLang(String code) =>
      _set(state.copyWith(translationLang: code));

  /// Pins the OpenCode model used for translation; empty restores OpenCode's
  /// own default.
  void setTranslationModel(String model) =>
      _set(state.copyWith(translationModel: model.trim()));
  void setFontFamily(String f) => _set(state.copyWith(fontFamily: f));
  void setChatAppearance(ChatAppearance a) =>
      _set(state.copyWith(chatAppearance: a));
  void setChatWallpaper(String wallpaper) =>
      _set(state.copyWith(chatWallpaper: wallpaper));
  void setChatWallpaperDim(double dim) =>
      _set(state.copyWith(chatWallpaperDim: dim.clamp(0, 0.8)));
  void setChatPrimaryBubbles(bool on) =>
      _set(state.copyWith(chatPrimaryBubbles: on));
  void setChatSendMarkdown(bool on) =>
      _set(state.copyWith(chatSendMarkdown: on));
  void setChatNotifications(bool on) =>
      _set(state.copyWith(chatNotifications: on));
  void setChatNotifyWhileViewing(bool on) =>
      _set(state.copyWith(chatNotifyWhileViewing: on));
  void setChatSendTypingStatus(bool on) =>
      _set(state.copyWith(chatSendTypingStatus: on));
  void setChatPrivacy(ChatPrivacy p) => _set(state.copyWith(chatPrivacy: p));
  void setChatLocalApi(bool on) => _set(state.copyWith(chatLocalApi: on));
  void setChatReactions(bool on) => _set(state.copyWith(chatReactions: on));
  void setChatStickerSuggestions(bool on) =>
      _set(state.copyWith(chatStickerSuggestions: on));
  void setChatLinkPreviews(LinkPreviewMode mode) =>
      _set(state.copyWith(chatLinkPreviews: mode));
  void setChatCacheLimitMb(int mb) =>
      _set(state.copyWith(chatCacheLimitMb: mb));
  void setChatAutoDownloadVideos(bool on) =>
      _set(state.copyWith(chatAutoDownloadVideos: on));
  void setChatAutoDownloadVideoMb(int mb) =>
      _set(state.copyWith(chatAutoDownloadVideoMb: mb));
  void setChatTextScale(double scale) =>
      _set(state.copyWith(chatTextScale: scale));
  void setMiniAppLiveLimit(int limit) =>
      _set(state.copyWith(miniAppLiveLimit: limit));
  void setMiniAppNotifyInBackground(bool on) =>
      _set(state.copyWith(miniAppNotifyInBackground: on));
  void setComponentRadius(double r) =>
      _set(state.copyWith(componentRadius: snapComponentRadius(r)));

  /// Sets the app primary color; pass `null` to fall back to the theme accent.
  void setAccentColor(int? value) =>
      _set(state.copyWith(accentColorValue: value));

  /// Sets the left sidebar width (logical px). Callers clamp to the allowed
  /// range before calling.
  void setSidebarWidth(double width) =>
      _set(state.copyWith(sidebarWidth: width));

  /// Sets a ticket table column's width under its `"<table>.<column>"` [key];
  /// `null` restores the column's default width.
  void setTableColumnWidth(String key, double? width) {
    final next = Map<String, double>.of(state.tableColumnWidths);
    width == null ? next.remove(key) : next[key] = width;
    _set(state.copyWith(tableColumnWidths: next));
  }

  /// Remembers [mode] as the view of the section [sectionId].
  void setViewMode(String sectionId, String mode) {
    if (state.viewModes[sectionId] == mode) return;
    _set(state.copyWith(viewModes: {...state.viewModes, sectionId: mode}));
  }

  /// Pins/unpins [key]: a ZenTao product (`accountId:productId`) or a
  /// GitLab / GitHub project. A ZenTao project is no pin: it only holds the
  /// executions, which are pinned one by one.
  void togglePinnedProject(String key) {
    final next = Set<String>.of(state.pinnedProjects);
    next.contains(key) ? next.remove(key) : next.add(key);
    _set(state.copyWith(pinnedProjects: next));
  }

  /// Pins/unpins a ZenTao [execution]. Matched by [PinnedExecution.key] so a
  /// second toggle removes it regardless of a since-changed display name.
  void togglePinnedExecution(PinnedExecution execution) {
    final next = List<PinnedExecution>.of(state.pinnedExecutions);
    final index = next.indexWhere((e) => e.key == execution.key);
    index >= 0 ? next.removeAt(index) : next.add(execution);
    _set(state.copyWith(pinnedExecutions: next));
  }

  /// Sets the Docs reader's look; `null` follows the app's theme again.
  void setDocsReaderBrightness(Brightness? b) =>
      _set(state.copyWith(docsReaderBrightness: b));

  void toggleCompanyTint() =>
      _set(state.copyWith(companyTint: !state.companyTint));
  void setLanguageCode(String code) =>
      _set(state.copyWith(locale: Locale(code)));
}

final appSettingsProvider =
    NotifierProvider<AppSettingsController, AppSettings>(
      AppSettingsController.new,
    );
