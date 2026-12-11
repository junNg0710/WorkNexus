import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_radii.dart';
import '../theme/app_typography.dart';
import '../util/image_decode_size.dart';

/// Small square workspace badge with its chosen icon, falling back to initials.
class WorkspaceBadge extends StatelessWidget {
  const WorkspaceBadge(
    this.color,
    this.short, {
    super.key,
    this.big = false,
    this.iconKey,
  });

  final Color color;
  final String short;
  final bool big;
  final String? iconKey;

  @override
  Widget build(BuildContext context) {
    final s = big ? 18.0 : 16.0;
    final imageBytes = workspaceIconImageBytes(iconKey);
    final icon = workspaceIconData(iconKey);
    return Container(
      width: s,
      height: s,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(context.radii.xs),
      ),
      clipBehavior: Clip.antiAlias,
      child: imageBytes != null
          ? Image.memory(
              imageBytes,
              width: s,
              height: s,
              fit: BoxFit.cover,
              cacheWidth: coverDecodeWidth(context, s),
              gaplessPlayback: true,
            )
          : icon == null
          ? Text(
              short,
              style:
                  (big ? context.typography.badgeLg : context.typography.badge)
                      .copyWith(color: context.colors.onColorInk),
            )
          : Icon(icon, size: big ? 12 : 10, color: context.colors.onColorInk),
    );
  }
}

/// Decoded icons by key. The same bytes object for the same key lets the
/// image cache recognise the icon: decoding the base64 afresh on every build
/// gave each rebuild a new cache entry and a new decode.
final _iconBytes = <String, Uint8List?>{};

/// Few workspaces have a picture; the bound only matters while one is being
/// edited (every pick is a new key).
const _maxCachedIcons = 32;

Uint8List? workspaceIconImageBytes(String? key) {
  const prefix = 'data:image/';
  if (key == null || !key.startsWith(prefix)) return null;
  if (_iconBytes.containsKey(key)) return _iconBytes[key];
  if (_iconBytes.length >= _maxCachedIcons) _iconBytes.clear();
  return _iconBytes[key] = _decodeIconBytes(key);
}

Uint8List? _decodeIconBytes(String key) {
  final marker = key.indexOf('base64,');
  if (marker == -1) return null;
  try {
    return Uint8List.fromList(base64Decode(key.substring(marker + 7)));
  } on FormatException {
    return null;
  }
}

const workspaceIconKeys = <String>[
  'briefcase',
  'home',
  'building',
  'rocket',
  'code',
  'storage',
];

IconData? workspaceIconData(String? key) => switch (key) {
  'briefcase' => LucideIcons.briefcase300,
  'home' => LucideIcons.house300,
  'building' => LucideIcons.building2300,
  'rocket' => LucideIcons.rocket300,
  'code' => LucideIcons.code300,
  'storage' => LucideIcons.database300,
  _ => null,
};

const workspaceColorChoices = <int>[
  0xFF16A99C,
  0xFFCF8A3A,
  0xFF8F63D6,
  0xFF3B82F6,
  0xFFE05561,
  0xFF2F8A52,
  0xFFDC2626,
  0xFF0891B2,
];
