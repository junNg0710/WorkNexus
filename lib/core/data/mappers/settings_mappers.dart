import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/widgets.dart' show Brightness, Locale;

import '../../database/database.dart';
import '../../settings/app_settings.dart';
import '../../settings/chat_appearance.dart';
import '../../settings/chat_privacy.dart';
import '../../settings/link_preview_mode.dart';
import '../../settings/pinned_execution.dart';
import '../../theme/app_palette.dart';

// The app's settings row, and the JSON some of its columns hold.

T _enumByName<T extends Enum>(List<T> values, String name, T fallback) =>
    values.firstWhere((e) => e.name == name, orElse: () => fallback);

AppSettings appSettingsFromRow(SettingRow r) => AppSettings(
  variant: _enumByName(
    AppThemeVariant.values,
    r.variant,
    AppThemeVariant.light,
  ),
  surface: _enumByName(SurfaceStyle.values, r.surface, SurfaceStyle.outline),
  density: _enumByName(AppDensity.values, r.density, AppDensity.comfortable),
  detailLayout: _enumByName(
    DetailLayout.values,
    r.detailLayout,
    DetailLayout.twoPane,
  ),
  boardLayout: _enumByName(
    BoardLayout.values,
    r.boardLayout,
    BoardLayout.board,
  ),
  dateFormat: _enumByName(
    DateDisplayFormat.values,
    r.dateFormat,
    DateDisplayFormat.iso,
  ),
  companyTint: r.companyTint,
  locale: Locale(r.localeCode),
  translationLang: r.translationLang,
  translationModel: r.translationModel,
  fontFamily: r.fontFamily,
  componentRadius: r.componentRadius,
  accentColorValue: r.accentColorValue,
  docsReaderBrightness: switch (r.docsReaderBrightness) {
    'light' => Brightness.light,
    'dark' => Brightness.dark,
    _ => null,
  },
  // `zentao-project:` keys came from a build that pinned ZenTao projects;
  // projects are no pins, so they are dropped (and gone on the next save).
  pinnedProjects: {
    for (final key in decodeLabels(r.pinnedProjectsJson))
      if (!key.startsWith('zentao-project:')) key,
  },
  pinnedExecutions: decodePinnedExecutions(r.pinnedExecutionsJson),
  sidebarWidth: r.sidebarWidth,
  tableColumnWidths: decodeColumnWidths(r.tableColumnWidthsJson),
  viewModes: decodeViewModes(r.viewModesJson),
  chatAppearance: _enumByName(
    ChatAppearance.values,
    // The Messenger style became ZenTao's, with the same layout.
    r.chatAppearance == 'messenger' ? 'zentao' : r.chatAppearance,
    ChatAppearance.zalo,
  ),
  chatPrimaryBubbles: r.chatPrimaryBubbles,
  chatWallpaper: r.chatWallpaper,
  chatWallpaperDim: r.chatWallpaperDim,
  chatSendMarkdown: r.chatSendMarkdown,
  chatNotifications: r.chatNotifications,
  chatNotifyWhileViewing: r.chatNotifyWhileViewing,
  chatSendTypingStatus: r.chatSendTypingStatus,
  chatPrivacy: ChatPrivacy(
    enabled: r.chatPrivacyMode,
    hidePreviews: r.chatBlurPreviews,
    hideIdentities: r.chatBlurIdentities,
    hideMessages: r.chatBlurMessages,
  ),
  chatLocalApi: r.chatLocalApi,
  chatReactions: r.chatReactions,
  chatStickerSuggestions: r.chatStickerSuggestions,
  chatLinkPreviews: _enumByName(
    LinkPreviewMode.values,
    r.chatLinkPreviews,
    LinkPreviewMode.full,
  ),
  chatCacheLimitMb: r.chatCacheLimitMb,
  chatAutoDownloadVideos: r.chatAutoDownloadVideos,
  chatAutoDownloadVideoMb: r.chatAutoDownloadVideoMb,
  chatTextScale: r.chatTextScale,
  miniAppLiveLimit: r.miniAppLiveLimit,
  miniAppNotifyInBackground: r.miniAppNotifyInBackground,
  themeFollowsSystem: r.themeFollowsSystem,
);

SettingsCompanion appSettingsToCompanion(AppSettings s) => SettingsCompanion(
  id: const Value(0),
  variant: Value(s.variant.name),
  surface: Value(s.surface.name),
  density: Value(s.density.name),
  detailLayout: Value(s.detailLayout.name),
  boardLayout: Value(s.boardLayout.name),
  dateFormat: Value(s.dateFormat.name),
  companyTint: Value(s.companyTint),
  localeCode: Value(s.locale.languageCode),
  translationLang: Value(s.translationLang),
  translationModel: Value(s.translationModel),
  fontFamily: Value(s.fontFamily),
  componentRadius: Value(s.componentRadius),
  accentColorValue: Value(s.accentColorValue),
  docsReaderBrightness: Value(s.docsReaderBrightness?.name),
  pinnedProjectsJson: Value(encodeLabels(s.pinnedProjects.toList())),
  pinnedExecutionsJson: Value(encodePinnedExecutions(s.pinnedExecutions)),
  sidebarWidth: Value(s.sidebarWidth),
  tableColumnWidthsJson: Value(jsonEncode(s.tableColumnWidths)),
  viewModesJson: Value(jsonEncode(s.viewModes)),
  chatAppearance: Value(s.chatAppearance.name),
  chatPrimaryBubbles: Value(s.chatPrimaryBubbles),
  chatWallpaper: Value(s.chatWallpaper),
  chatWallpaperDim: Value(s.chatWallpaperDim),
  chatSendMarkdown: Value(s.chatSendMarkdown),
  chatNotifications: Value(s.chatNotifications),
  chatNotifyWhileViewing: Value(s.chatNotifyWhileViewing),
  chatSendTypingStatus: Value(s.chatSendTypingStatus),
  chatPrivacyMode: Value(s.chatPrivacy.enabled),
  chatBlurPreviews: Value(s.chatPrivacy.hidePreviews),
  chatBlurIdentities: Value(s.chatPrivacy.hideIdentities),
  chatBlurMessages: Value(s.chatPrivacy.hideMessages),
  chatLocalApi: Value(s.chatLocalApi),
  chatReactions: Value(s.chatReactions),
  chatStickerSuggestions: Value(s.chatStickerSuggestions),
  chatLinkPreviews: Value(s.chatLinkPreviews.name),
  chatCacheLimitMb: Value(s.chatCacheLimitMb),
  chatAutoDownloadVideos: Value(s.chatAutoDownloadVideos),
  chatAutoDownloadVideoMb: Value(s.chatAutoDownloadVideoMb),
  chatTextScale: Value(s.chatTextScale),
  miniAppLiveLimit: Value(s.miniAppLiveLimit),
  miniAppNotifyInBackground: Value(s.miniAppNotifyInBackground),
  themeFollowsSystem: Value(s.themeFollowsSystem),
);

/// Decodes the persisted pinned-executions column; tolerates malformed rows.
List<PinnedExecution> decodePinnedExecutions(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is! List) return const <PinnedExecution>[];
    return [
      for (final item in decoded)
        if (item is Map)
          PinnedExecution.fromJson(Map<String, dynamic>.from(item)),
    ];
  } on FormatException {
    return const <PinnedExecution>[];
  }
}

/// Decodes the persisted table column widths; tolerates malformed rows.
Map<String, double> decodeColumnWidths(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map) return const <String, double>{};
    return {
      for (final MapEntry(:key, :value) in decoded.entries)
        if (key is String && value is num) key: value.toDouble(),
    };
  } on FormatException {
    return const <String, double>{};
  }
}

/// Decodes the persisted per-section view modes; tolerates malformed rows.
Map<String, String> decodeViewModes(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map) return const <String, String>{};
    return {
      for (final MapEntry(:key, :value) in decoded.entries)
        if (key is String && value is String) key: value,
    };
  } on FormatException {
    return const <String, String>{};
  }
}

String encodePinnedExecutions(List<PinnedExecution> executions) =>
    jsonEncode([for (final e in executions) e.toJson()]);
