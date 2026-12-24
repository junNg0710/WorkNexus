import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/domain/entities/ci_job.dart';
import '../../../../core/domain/value_objects/ci_job_link.dart';
import '../../../../core/theme/app_sizes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/tools/ci_jobs.dart';
import '../../../../core/widgets/app_context_menu.dart';
import '../../../../core/widgets/app_icon_button.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/usecases/list_ci_job_actions.dart';
import 'chat_avatar.dart';
import 'ci_install_panel.dart';
import 'ci_job_actions.dart';
import 'ci_job_labels.dart';
import 'preview_ink.dart';
import 'ticket_main_action.dart';

/// The bottom of a CI job's card: who started it and when, the action that
/// fits where it is (install, view its log, run it now), the rest under "…".
class CiJobFooter extends ConsumerWidget {
  const CiJobFooter({
    super.key,
    required this.url,
    required this.link,
    required this.job,
  });

  final String url;
  final CiJobLink link;
  final CiJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    final ink = PreviewInk.of(context);
    final (:main, :more) = const ListCiJobActions()(job, link);
    final at = job.createdAt ?? job.startedAt;
    final who = job.startedBy;
    final ago = at == null ? null : ciAgo(l, at);
    final line = switch ((who, ago)) {
      (final who?, final ago?) => l.ciStartedBy(who, ago),
      (null, final ago?) => l.ciStartedWhen(ago),
      (final who?, null) => who,
      _ => '',
    };
    Future<void> run(CiJobAction action) => runCiJobAction(
      context,
      ref,
      url: url,
      link: link,
      job: job,
      action: action,
    );
    return Row(
      spacing: s.md,
      children: [
        if (who != null)
          ChatAvatar(name: who, diameter: context.sizes.ticketAvatar),
        Expanded(
          child: Text(
            line,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.typography.bodySm.copyWith(color: ink.meta),
          ),
        ),
        if (main != null)
          main.kind == CiJobActionKind.install
              ? _InstallButton(
                  link: link,
                  job: job,
                  lanOrigin: switch (ref.watch(ciJobsProvider)) {
                    final jobs? => ref.watch(jobs.lanOrigin(url)),
                    null => null,
                  },
                )
              : TicketMainAction(
                  label: ciActionLabel(l, main),
                  onTap: () => run(main),
                ),
        if (more.isNotEmpty)
          _More(
            label: l.ciMore(ciBuildName(l, job)),
            actions: more,
            onPick: run,
          ),
      ],
    );
  }
}

/// "Install", opening the build's install codes over the card.
class _InstallButton extends StatefulWidget {
  const _InstallButton({
    required this.link,
    required this.job,
    required this.lanOrigin,
  });

  final CiJobLink link;
  final CiJob job;
  final String? lanOrigin;

  @override
  State<_InstallButton> createState() => _InstallButtonState();
}

class _InstallButtonState extends State<_InstallButton> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) => MenuAnchor(
    controller: _menu,
    style: appMenuAnchorStyle,
    alignmentOffset: Offset(0, context.spacing.xs),
    menuChildren: [
      CiInstallPanel(
        link: widget.link,
        job: widget.job,
        lanOrigin: widget.lanOrigin,
      ),
    ],
    builder: (context, controller, _) => TicketMainAction(
      label: AppL10n.of(context).ciInstall,
      onTap: () async {
        controller.isOpen ? controller.close() : controller.open();
      },
    ),
  );
}

class _More extends StatelessWidget {
  const _More({
    required this.label,
    required this.actions,
    required this.onPick,
  });

  final String label;
  final List<CiJobAction> actions;
  final void Function(CiJobAction action) onPick;

  @override
  Widget build(BuildContext context) => AppIconButton(
    icon: LucideIcons.ellipsis300,
    size: AppIconButtonSize.small,
    color: PreviewInk.of(context).meta,
    tooltip: label,
    onPressed: () => _open(context),
  );

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final l = AppL10n.of(context);
    final cancel = actions.indexWhere((a) => a.kind == CiJobActionKind.cancel);
    final picked = await showAppContextMenu(
      context,
      at: box.localToGlobal(Offset(0, box.size.height + context.spacing.xs)),
      entries: [
        for (final (i, a) in actions.indexed)
          AppMenuEntry(
            icon: ciActionGlyph(a.kind),
            label: ciActionLabel(l, a),
            destructive: i == cancel,
            dividerBefore: i > 0 && i == cancel,
          ),
      ],
    );
    if (picked != null && context.mounted) onPick(actions[picked]);
  }
}
