import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/di/providers.dart';
import '../../core/domain/entities/account.dart';
import '../../core/domain/value_objects/provider_type.dart';
import '../../core/navigation/navigation_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../core/tools/tool_module.dart';
import '../../core/tools/tool_registry_provider.dart';
import '../../core/widgets/hover_surface.dart';
import '../../l10n/app_localizations.dart';
import 'account_crumb_menu.dart';
import 'settings_nav_pane.dart';
import 'workspace_breadcrumb_trigger.dart';
import 'workspace_switcher_popover.dart';

/// The contextual navigation breadcrumb on the left side of the title bar
/// (design §2, specs S2.1): `[badge] Workspace ▾ / Tool / Section / Scope`.
class WorkspaceBreadcrumb extends ConsumerStatefulWidget {
  const WorkspaceBreadcrumb({super.key});

  @override
  ConsumerState<WorkspaceBreadcrumb> createState() =>
      _WorkspaceBreadcrumbState();
}

class _WorkspaceBreadcrumbState extends ConsumerState<WorkspaceBreadcrumb> {
  final MenuController _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    final l = AppL10n.of(context);
    final activeWs = ref.watch(activeWorkspaceProvider);
    final nav = ref.watch(appNavProvider);
    final accounts = ref.watch(accountsProvider).asData?.value ?? const [];
    final registry = ref.watch(toolRegistryProvider);

    if (activeWs == null) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        MenuAnchor(
          controller: _menuController,
          alignmentOffset: Offset(0, s.xs),
          style: const MenuStyle(
            backgroundColor: WidgetStatePropertyAll(Colors.transparent),
            shadowColor: WidgetStatePropertyAll(Colors.transparent),
            elevation: WidgetStatePropertyAll(0),
            padding: WidgetStatePropertyAll(EdgeInsets.zero),
          ),
          menuChildren: [
            WorkspaceSwitcherPopover(onClose: _menuController.close),
          ],
          builder: (context, controller, child) {
            return WorkspaceBreadcrumbTrigger(
              workspace: activeWs,
              isOpen: controller.isOpen,
              onTap: () =>
                  controller.isOpen ? controller.close() : controller.open(),
            );
          },
        ),
        ...switch (nav.rail) {
          WorkspaceTarget() => _segments(context, [
            switch (nav.workspaceSection) {
              WorkspaceSection.overview => l.overview,
              WorkspaceSection.members => l.members,
            },
          ]),
          ChatTarget() => _segments(context, [l.chat]),
          SettingsTarget() => _segments(context, [
            l.settings,
            switch (ref.watch(shownSettingsSectionProvider)) {
              SettingsSection.general => l.settingsGeneral,
              SettingsSection.translation => l.translationSection,
              SettingsSection.miniApps => l.miniAppSettingsTitle,
              SettingsSection.ci => l.ciSettingsTitle,
              SettingsSection.panicSwitch => l.panicSwitchTitle,
              SettingsSection.integrations => l.integrations,
            },
          ]),
          AccountTarget(:final accountId) => _buildAccountSegments(
            context,
            ref,
            accountId,
            accounts,
            registry,
            nav,
            l,
          ),
        },
      ],
    );
  }

  /// A place's own trail: each label after a separator.
  List<Widget> _segments(BuildContext context, List<String> labels) {
    final c = context.colors;
    return [
      for (final label in labels) ...[
        _Separator(color: c.textTertiary),
        Text(
          label,
          style: context.typography.bodySmStrong.copyWith(color: c.textPrimary),
        ),
      ],
    ];
  }

  List<Widget> _buildAccountSegments(
    BuildContext context,
    WidgetRef ref,
    String accountId,
    List<Account> accounts,
    Map<dynamic, ToolModule> registry,
    AppNavState nav,
    AppL10n l,
  ) {
    final c = context.colors;
    final account = accounts.where((a) => a.id == accountId).firstOrNull;
    if (account == null) return const [];

    final module = registry[account.providerType];
    if (module == null) return const [];

    final hasMultiple =
        accounts.where((a) => a.providerType == account.providerType).length >
        1;
    final toolLabel = hasMultiple
        ? account.handle
        : account.providerType.displayName;

    final loc = nav.locations[accountId];
    final activeSectionId = loc?.section ?? module.defaultSection;
    final sec = module.sections
        .where((s) => s.id == activeSectionId)
        .firstOrNull;
    final sectionLabel = sec?.label(l) ?? activeSectionId.value;

    final scopeId = loc?.scopeId;
    final hasScope = scopeId != null && scopeId.isNotEmpty;

    // ZenTao's accounts are picked here: its places sit on the rail, not
    // one button per account.
    final siblings = [
      for (final a in ref.watch(sortedActiveAccountsProvider))
        if (a.providerType == account.providerType) a,
    ];
    final widgets = <Widget>[
      _Separator(color: c.textTertiary),
      if (account.providerType == ProviderType.zentao && siblings.length > 1)
        AccountCrumbMenu(
          account: account,
          accounts: siblings,
          module: module,
          section: activeSectionId,
        )
      else
        _BreadcrumbLink(
          label: toolLabel,
          isLast: false,
          onTap: () {
            ref
                .read(appNavProvider.notifier)
                .selectAccount(account.id, module: module);
          },
        ),
      _Separator(color: c.textTertiary),
      _BreadcrumbLink(
        label: sectionLabel,
        isLast: !hasScope,
        onTap: hasScope
            ? () {
                ref.read(appNavProvider.notifier).selectScope(null);
              }
            : null,
      ),
    ];

    if (hasScope && loc != null) {
      widgets.addAll([
        _Separator(color: c.textTertiary),
        Text(
          switch (module.scopeTitle(account, loc)) {
                final title? => ref.watch(title),
                null => null,
              } ??
              scopeId,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.typography.bodySmStrong.copyWith(color: c.textPrimary),
        ),
      ]);
    }

    return widgets;
  }
}

class _Separator extends StatelessWidget {
  const _Separator({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final s = context.spacing;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.xs),
      child: Text(
        '/',
        style: context.typography.captionSm.copyWith(color: color),
      ),
    );
  }
}

class _BreadcrumbLink extends StatelessWidget {
  const _BreadcrumbLink({
    required this.label,
    required this.isLast,
    this.onTap,
  });

  final String label;
  final bool isLast;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.spacing;
    final r = context.radii;

    if (isLast || onTap == null) {
      return Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.typography.bodySmStrong.copyWith(color: c.textPrimary),
      );
    }

    return HoverSurface(
      onTap: onTap!,
      borderRadius: BorderRadius.circular(r.sm),
      padding: EdgeInsets.symmetric(horizontal: s.xs, vertical: s.none),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.typography.bodySm.copyWith(color: c.textSecondary),
      ),
    );
  }
}
