import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/value_objects/ci_install_option.dart';

/// What the person last picked in each CI job's Install, by the job's
/// address: opened again, it shows the same platform and source. Kept while
/// the app runs, never saved; the popover itself goes when it closes.
class CiInstallPicks extends Notifier<Map<String, CiInstallPick>> {
  @override
  Map<String, CiInstallPick> build() => const {};

  void pick(String job, {String? platform, CiInstallSource? source}) {
    final was = state[job];
    state = {
      ...state,
      job: (platform: platform ?? was?.platform, source: source ?? was?.source),
    };
  }
}

/// Not disposed: the picks outlive every popover, for the whole run.
final ciInstallPicksProvider =
    NotifierProvider<CiInstallPicks, Map<String, CiInstallPick>>(
      CiInstallPicks.new,
    );
