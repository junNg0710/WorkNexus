import 'package:flutter/material.dart';

/// **Dimension** tokens exposed to the widget tree via [ThemeExtension]: icon
/// sizes, control heights and container widths.
///
/// Spacing tokens are gaps; these are the sizes of things. Reach for them
/// instead of literal pixel values or `spacing.xl6 * k` arithmetic. The scale
/// is identical across theme variants, so [lerp]/[copyWith] are no-ops. Read
/// it with the `context.sizes` getter.
@immutable
class AppSizes extends ThemeExtension<AppSizes> {
  const AppSizes();

  // ---- Icons (Lucide, weight 300) ----
  double get iconXs => 12; // inline with captions, chip affordances
  double get iconSm => 14; // inside dense rows, inputs, chips
  double get iconMd => 16; // toolbar / icon buttons, menu entries
  double get iconLg => 20; // rail, prominent header actions
  double get iconXl => 24; // empty / error state glyphs

  // ---- Controls (desktop pointer targets) ----
  double get controlSm =>
      28; // icon buttons, chips, sidebar rows — minimum target
  double get controlMd => 32; // toolbar controls, inputs, tabs
  double get controlLg => 36; // primary page actions
  double get stateTile => 48; // the icon tile above an empty / error message

  // ---- Containers ----
  double get dialogSm => 400; // confirms, single-field prompts
  double get dialogMd => 480; // forms
  double get dialogLg => 640; // rich content (release notes, profiles)
  double get sidePanel => 400; // slide-over panels (notifications, threads)
  double get boardColumn => 272; // one kanban column
  double get boardColumnFolded => 44; // a kanban column folded to a strip
  double get boardColumnHeader => 42; // a 2.0 column's header line
  double get boardColumnDot => 9; // a 2.0 column's status dot
  double get boardSearchMax => 340; // a 2.0 board's search, at its widest
  double get boardSearchBasis => 150; // …and before it takes half the room
  double get paneRow => 34; // a row of a 2.0 page's side pane
  double get segmentTab => 26; // a 2.0 segment, on its 32 track
  double get pageHeader => 60; // a 2.0 page's header line (title, counts)

  // A 2.0 ticket list: its header line, a group band (with the gap above
  // it), the least a row is tall, the tick and ⋯ columns, the least the
  // title takes, and a status track with its bars.
  double get listHeader => 34;
  double get listBand => 44;
  double get listRow => 44;
  double get listTick => 30;
  double get listMore => 34;
  double get listTitleMin => 200;
  double get listTrack => 44;
  double get listTrackBar => 4;
  double get listHoursBar => 3;

  // …and its columns' widths.
  double get listStatus => 150;
  double get listSeverity => 66;
  double get listPriority => 66;
  double get listPeople => 84;
  double get listType => 112;
  double get listResolution => 104;
  double get listSprint => 112;
  double get listHours => 124;
  double get listDue => 98;
  double get listUpdated => 76;
  double get boardFace => 26; // a face in a card's stack of people
  double get boardFaceOverlap => 5; // how far each face lies over the last
  double get priorityBars => 12; // the four bars of a priority, tallest
  double get priorityBar => 3; // and each one's width
  double get stateMessage => 360; // max line length of an empty / error message
  double get pageMaxWidth => 1000; // content of a full page (workspace pages)
  double get readingWidth => 780; // a long-form document column (~80 chars)
  double get mediaPreview => 360; // an inline video frame in a ticket timeline

  // ---- Chat ----
  double get chatHeader => 60; // the bar over the list, the chat, the panel
  double get chatStrip => 40; // pins / open work / search under the header
  double get chatBehindInput => 24; // how far messages go on behind the input
  double get chatPanel => 360; // the panel beside the chat
  double get chatMembersRow => 46; // a group's faces in the Info tab
  double get chatLinkThumb => 44; // a link's picture in the panel
  double get chatChip => 26; // reactions and "N replies" under a message
  double get chatSticker =>
      128; // a sticker in the chat, whatever size it was sent at
  double get ticketCard => 420; // a ticket shown under its message
  double get ticketList => 480; // several of them, a row each
  double get previewGap => 3; // between a message and what hangs on it
  double get previewConnector => 1.5; // the line across that gap
  double get previewHeader => 31; // the strip over a preview, at least
  double get ticketPreviewRest => 70; // a ticket's steps and person, about
  double get linkPreview => 72; // what a web page says, and its picture
  double get linkPreviewPlay => 52; // the play button on a linked video
  double get linkPreviewTile => 40; // a page without a picture: its globe
  double get linkPreviewSite => 16; // the site's letter before its address
  double get mrChangeCell => 7; // a cell of a merge request's change bar
  double get taskHoursBar => 56; // a task's hours on its card, never wider
  double get taskHoursBarThick => 4; // and how thick that bar is
  double get miniPreviewPad => 9; // above and below a short link preview
  double get miniPreviewLead => 20; // its icon's or site letter's room
  double get miniPreviewIcon => 18; // the icon in that room
  double get miniPreviewLines => 3; // between its two lines
  double get miniPreviewThumb => 76; // a page's picture beside it, wide
  double get miniPreviewVideo => 72; // a video's picture beside it, wide
  double get miniPreviewThumbTall => 40; // and how tall either is
  double get miniPreviewPlay => 22; // the play disc on a video's picture
  double get ciInstallPanel => 296; // a build's install codes
  double get ciInstallQr => 180; // the code in it, quiet zone included
  double get ciJobLoading => 220; // a build card's rows, while it is read
  double get ticketProgress => 220; // a row's steps, at most
  double get ticketProgressBar => 3; // and how thick they are
  double get ticketRowAction => 74; // a row's button, at least
  double get ticketAvatar => 22; // who has the ticket, on its card
  double get detailFace => 32; // a person under a ticket's title on its page
  double get severityDot => 9; // a severity's colour beside its name
  double get statusStepBar => 5; // one step's bar in a ticket's status track
  double get peopleRoleLabel =>
      72; // the role column of a ticket's people popover
  double get commentBoxMax => 240; // a page-foot comment box, before it scrolls
  double get fileCard => 350; // a file sent in a message
  double get fileTileMin => 220; // a file inside a bubble, at least
  double get chatAttachmentThumb => 84; // a file waiting in the composer
  double get chatToolIcon => 18; // the composer's tools
  double get chatSend => 34; // its send button

  // ---- Shell layout (unified workspace shell) ----
  double get railWidth => 76;
  double get toolPaneWidth => 300;
  double get ticketPaneWidth => 232; // a 2.0 Tasks / Bugs page's side pane
  // Narrowed in a narrow window: still room for its section tabs side by
  // side, and for each chat's name and last message.
  double get toolPaneCompactWidth => 240;
  double get titleBarHeight => 56;

  /// The title bar on macOS; the traffic lights are centred in it by
  /// macos/Runner/MainFlutterWindow.swift, which has the same height.
  double get macTitleBarHeight => 52;

  /// What macOS's traffic lights take of the window's top-left corner,
  /// placed 19pt in by macos/Runner/MainFlutterWindow.swift.
  double get macTrafficLights => 80;
  double get detailPanelWidth => 460;
  double get railButton => 32;
  Size get switcherPopover => const Size(360, 440);
  double get switcherPopoverWidth => 360;
  double get switcherPopoverHeight => 440;

  @override
  AppSizes copyWith() => const AppSizes();

  @override
  AppSizes lerp(covariant AppSizes? other, double t) => other ?? this;
}

/// Convenience accessor: `context.sizes`.
extension AppSizesContext on BuildContext {
  AppSizes get sizes => Theme.of(this).extension<AppSizes>()!;
}
