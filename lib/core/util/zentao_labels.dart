/// Display labels for ZenTao's coded fields (severity / bug type), shared by the
/// detail panel and any board chip. Lives in `core/` because the ZenTao bug
/// entity is a shared-kernel type (`core/domain`) consumed by ≥ 2 features.
///
/// ZenTao ships these as configurable server-side dictionaries; the maps below
/// cover the stock English set and fall back to the raw code when unknown.
library;

/// ZenTao `severity` (1 = most severe … 4 = least) → short label.
String? zentaoSeverityLabel(int? severity) => switch (severity) {
  1 => 'Critical',
  2 => 'Major',
  3 => 'Minor',
  4 => 'Trivial',
  _ => null,
};

const _bugTypes = <String, String>{
  'codeerror': 'Code error',
  'config': 'Config',
  'install': 'Installation',
  'security': 'Security',
  'performance': 'Performance',
  'standard': 'Standard',
  'automation': 'Automation',
  'designdefect': 'Design defect',
  'interface': 'Interface',
  'designchange': 'Design change',
  'others': 'Others',
};

/// The stock ZenTao bug type codes, in ZenTao's own order.
Iterable<String> get zentaoBugTypeCodes => _bugTypes.keys;

/// ZenTao `type` code (e.g. `codeerror`) → readable label; unknown codes are
/// returned capitalized.
String? zentaoBugTypeLabel(String? type) {
  final code = type?.trim().toLowerCase();
  if (code == null || code.isEmpty) return null;
  final mapped = _bugTypes[code];
  if (mapped != null) return mapped;
  return code[0].toUpperCase() + code.substring(1);
}

const _taskTypes = <String, String>{
  'design': 'Design',
  'devel': 'Development',
  'request': 'Feature request',
  'test': 'Testing',
  'study': 'Research',
  'discuss': 'Discussion',
  'ui': 'UI',
  'affair': 'Transaction',
  'misc': 'Misc',
};

/// ZenTao task `type` code (e.g. `devel`) → readable label; unknown codes are
/// returned capitalized.
String? zentaoTaskTypeLabel(String? type) {
  final code = type?.trim().toLowerCase();
  if (code == null || code.isEmpty) return null;
  return _taskTypes[code] ?? code[0].toUpperCase() + code.substring(1);
}

const _resolutions = <String, String>{
  'bydesign': 'By design',
  'duplicate': 'Duplicate',
  'external': 'External',
  'fixed': 'Fixed',
  'notrepro': 'Irreproducible',
  'willnotfix': "Won't fix",
  'postponed': 'Postponed',
  'tostory': 'Converted to story',
};

/// The stock ZenTao bug resolution codes, in ZenTao's own order.
Iterable<String> get zentaoResolutionCodes => _resolutions.keys;

/// ZenTao bug `resolution` code (e.g. `fixed`) → readable label. Unknown codes
/// are returned as-is; null/empty → null.
String? zentaoResolutionLabel(String? resolution) {
  final code = resolution?.trim().toLowerCase();
  if (code == null || code.isEmpty) return null;
  return _resolutions[code] ?? resolution!.trim();
}

const _systems = <String, String>{
  'android': 'Android',
  'ios': 'iOS',
  'osx': 'macOS',
  'windows': 'Windows',
  'win11': 'Windows 11',
  'win10': 'Windows 10',
  'linux': 'Linux',
  'ubuntu': 'Ubuntu',
  'chromeos': 'ChromeOS',
};

const _browsers = <String, String>{
  'chrome': 'Chrome',
  'edge': 'Edge',
  'firefox': 'Firefox',
  'safari': 'Safari',
  'opera': 'Opera',
};

/// ZenTao `os` code (e.g. `android`) → the system's name; unknown codes are
/// returned capitalized.
String zentaoSystemLabel(String code) => _named(_systems, code);

/// ZenTao `browser` code (e.g. `chrome`) → the browser's name; unknown codes
/// are returned capitalized.
String zentaoBrowserLabel(String code) => _named(_browsers, code);

String _named(Map<String, String> names, String code) {
  final key = code.trim().toLowerCase();
  if (key.isEmpty) return key;
  return names[key] ?? key[0].toUpperCase() + key.substring(1);
}

/// A human-readable file size (`39124123` → `37.3 MB`). Null/negative → null.
String? formatFileSize(int? bytes) {
  if (bytes == null || bytes < 0) return null;
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var size = bytes / 1024;
  var unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit++;
  }
  final rounded = size >= 100
      ? size.toStringAsFixed(0)
      : size.toStringAsFixed(1);
  return '$rounded ${units[unit]}';
}
