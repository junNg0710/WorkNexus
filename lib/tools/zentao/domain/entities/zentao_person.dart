import 'package:freezed_annotation/freezed_annotation.dart';

part 'zentao_person.freezed.dart';

/// A ZenTao user of an account, as chat knows them, for Spotlight.
@freezed
abstract class ZenTaoPerson with _$ZenTaoPerson {
  const factory ZenTaoPerson({
    required String accountId,
    required int userId,

    /// Their login handle.
    required String login,

    /// Their real name, else their login.
    required String name,
    String? avatarUrl,

    /// What they do (`dev`, `qa`, `pm`…), when ZenTao says.
    String? role,
  }) = _ZenTaoPerson;
}
