/// How much the chat shows under a message for the links in it. One choice
/// for the whole app.
enum LinkPreviewMode {
  /// Links stay text in the bubble: nothing under the message, and no page
  /// is read for one.
  off,

  /// One frame under the message, two short lines for each link: its name,
  /// its state and the key facts.
  minimal,

  /// A card for each link, with its picture, its steps and what to do next.
  full,
}
