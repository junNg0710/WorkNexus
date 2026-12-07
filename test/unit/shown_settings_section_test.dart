import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/app/shell/settings_nav_pane.dart';
import 'package:work_nexus/core/domain/entities/account.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/navigation/navigation_providers.dart';
import 'package:work_nexus/features/panic_switch/presentation/providers/panic_switch_providers.dart';

void main() {
  SettingsSection shown({required Account? panicAccount}) {
    final c = ProviderContainer(
      overrides: [panicSwitchAccountProvider.overrideWithValue(panicAccount)],
    );
    addTearDown(c.dispose);
    c.read(appNavProvider.notifier).selectSettings(SettingsSection.panicSwitch);
    return c.read(shownSettingsSectionProvider);
  }

  test('shows "Thầy vô" to whoever may see it', () {
    const account = Account(
      id: 'z',
      workspaceId: 'w',
      providerType: ProviderType.zentao,
      handle: 'h',
    );
    expect(shown(panicAccount: account), SettingsSection.panicSwitch);
  });

  test('falls back to General once "Thầy vô" is out of reach', () {
    expect(shown(panicAccount: null), SettingsSection.general);
  });
}
