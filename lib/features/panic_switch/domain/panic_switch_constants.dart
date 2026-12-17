/// Fixed facts of the panic switch ("Thầy vô").
abstract final class PanicSwitchConstants {
  /// The file name the sticker is sent under. The chat server gives every
  /// upload a new id and carries no sticker identity, so this reserved name is
  /// what receivers recognise it by.
  static const stickerFileName = 'worknexus-thayvo-v1.png';

  /// The demo trigger's sticker: the same picture under another name, so a
  /// demo never sets off the team's switch.
  static const demoStickerFileName = 'worknexus-thayvo-demo-v1.png';

  /// The feature is only offered to people signed in to this ZenTao.
  static const zentaoBaseUrl = 'https://zentao.oasoft.xyz:4433/zentao';

  /// The team's group ("VN Mobile+Tester") on that ZenTao's chat: the feature
  /// is only offered to its members, and it is picked by default until the
  /// user chooses one. Known by its id, as a name can be copied or changed.
  static const teamGroupGid = '54cc78e8-3f12-4023-a54e-fd833b4358b4';

  /// A sticker older than this is ignored: a guard against messages that
  /// arrive late (after a reconnect) setting the switch off long after.
  static const freshWindow = Duration(seconds: 30);

  static const defaultDebounceSeconds = 60;

  /// The bundled sticker set the switch's sticker belongs to: shown only to
  /// people the feature is offered to.
  static const stickerPack = 'WorkNexus';
}
