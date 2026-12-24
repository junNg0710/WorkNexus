import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_expandable_card.dart';
import '../../../../core/widgets/app_snack.dart';
import '../../../../core/widgets/connection_text_field.dart';
import '../../../../core/widgets/inline_status.dart';
import '../../../../l10n/app_localizations.dart';
import '../../domain/entities/ci_server.dart';
import '../providers/ci_providers.dart';

/// Settings → CI/CD: the CI server whose job links get a card in chat, and
/// the key that lets those cards start, cancel and retry builds.
class CiServerSettingsCard extends ConsumerWidget {
  const CiServerSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppL10n.of(context);
    final server = ref.watch(ciServerProvider);
    return AppExpandableCard(
      icon: LucideIcons.package300,
      title: l.ciSettingsTitle,
      summary: switch (server) {
        AsyncData(value: final s?) => Uri.tryParse(s.baseUrl)?.host ?? '',
        _ => l.ciSettingsNone,
      },
      sections: [
        AppExpandableCardSection(
          title: l.ciServerSection,
          hint: l.ciServerHint,
          child: switch (server) {
            AsyncData(:final value) => _ServerForm(saved: value),
            AsyncError() => const _ServerForm(saved: null),
            _ => const AppInlineSpinner(),
          },
        ),
      ],
    );
  }
}

class _ServerForm extends ConsumerStatefulWidget {
  const _ServerForm({required this.saved});

  final CiServer? saved;

  @override
  ConsumerState<_ServerForm> createState() => _ServerFormState();
}

class _ServerFormState extends ConsumerState<_ServerForm> {
  late final _url = TextEditingController(text: widget.saved?.baseUrl ?? '');
  late final _key = TextEditingController(text: widget.saved?.apiKey ?? '');
  var _obscure = true;
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    super.dispose();
  }

  CiServerController get _controller =>
      ref.read(ciServerControllerProvider.notifier);

  /// Checks that the server answers, then keeps it.
  Future<void> _save() async {
    final l = AppL10n.of(context);
    final parsed = _controller.parse(baseUrl: _url.text, apiKey: _key.text);
    final server = parsed.valueOrNull;
    if (server == null) {
      setState(() => _error = l.ciServerInvalid);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    // Taken before the save, which rebuilds this form from scratch.
    final messenger = ScaffoldMessenger.of(context);
    final checked = await _controller.check(server);
    if (!mounted) return;
    if (checked.failureOrNull case final failure?) {
      setState(() {
        _busy = false;
        _error = l.ciServerUnreachable(failure.message);
      });
      return;
    }
    final saved = await _controller.save(server);
    if (saved.isOk) showAppSnackOn(messenger, l.ciServerSaved);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _url.text = server.baseUrl;
      _error = saved.isErr ? l.ciServerSaveFailed : null;
    });
  }

  Future<void> _remove() async {
    await _controller.clear();
    if (!mounted) return;
    setState(() {
      _url.clear();
      _key.clear();
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppL10n.of(context);
    final s = context.spacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: s.lg,
      children: [
        ConnectionTextField(
          label: l.ciServerUrl,
          controller: _url,
          hint: l.ciServerUrlHint,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
        ConnectionTextField(
          label: l.ciServerKey,
          controller: _key,
          hint: l.ciServerKeyHint,
          obscure: _obscure,
          onSubmitted: (_) => _save(),
          trailing: AppButton.text(
            size: AppButtonSize.small,
            onPressed: () => setState(() => _obscure = !_obscure),
            child: Text(_obscure ? l.openCodeShowKey : l.openCodeHideKey),
          ),
        ),
        if (_error case final error?) AppInlineNote(text: error, isError: true),
        Row(
          spacing: s.md,
          children: [
            AppButton.filled(
              isLoading: _busy,
              onPressed: _busy || _url.text.trim().isEmpty ? null : _save,
              child: Text(l.ciServerSave),
            ),
            if (widget.saved != null)
              AppButton.textNeutral(
                onPressed: _busy ? null : _remove,
                child: Text(l.ciServerRemove),
              ),
          ],
        ),
      ],
    );
  }
}
