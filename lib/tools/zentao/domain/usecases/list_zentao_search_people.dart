import '../../../../core/error/failure.dart';
import '../../../../core/error/result.dart';
import '../entities/zentao_person.dart';
import '../repositories/zentao_chat_search.dart';

/// The people Spotlight searches, and the first [failure] when an account's
/// could not be read (the other accounts' still count).
typedef ZenTaoPeopleSource = ({List<ZenTaoPerson> people, Failure? failure});

/// Gathers the users of every searched account for Spotlight.
class ListZenTaoSearchPeople {
  const ListZenTaoSearchPeople(this._chats);

  final ZenTaoChatSearch _chats;

  Future<ZenTaoPeopleSource> call(List<String> accountIds) async {
    final people = <ZenTaoPerson>[];
    Failure? failure;
    for (final id in accountIds) {
      switch (await _chats.people(id)) {
        case Ok(:final value):
          people.addAll(value);
        case Err(failure: final f):
          failure ??= f;
      }
    }
    return (people: people, failure: failure);
  }
}
