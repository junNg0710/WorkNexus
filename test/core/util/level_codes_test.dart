import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:work_nexus/core/domain/value_objects/priority.dart';
import 'package:work_nexus/core/domain/value_objects/provider_type.dart';
import 'package:work_nexus/core/theme/semantic.dart';
import 'package:work_nexus/core/util/labels.dart';
import 'package:work_nexus/l10n/app_localizations.dart';
import 'package:work_nexus/shared/board/domain/usecases/derive_board_facets.dart';
import 'package:work_nexus/shared/board/presentation/widgets/facet_labels.dart';

/// Priority and severity read as the List shows them, P1…P4 and S1…S4,
/// wherever a short label is wanted.
void main() {
  final l = lookupAppL10n(const Locale('en'));

  test('priorities are P1 (urgent) to P4 (low)', () {
    expect(Priority.values.map(priorityCode), ['P1', 'P2', 'P3', 'P4']);
  });

  test('severities are S1 (the worst) to S4', () {
    expect([1, 2, 3, 4].map(severityCode), ['S1', 'S2', 'S3', 'S4']);
  });

  test("ZenTao's priority tag reads P1, not Pri 1", () {
    expect(priorityLabel(ProviderType.zentao, Priority.urgent), 'P1');
    expect(priorityLabel(ProviderType.zentao, Priority.low), 'P4');
  });

  test('filter options and chips read P1… and S1…', () {
    expect(facetLabel(l, BoardFacetKind.priority, 'urgent'), 'P1');
    expect(facetLabel(l, BoardFacetKind.priority, 'medium'), 'P3');
    expect(facetLabel(l, BoardFacetKind.severity, '1'), 'S1');
    expect(facetLabel(l, BoardFacetKind.severity, '4'), 'S4');
    // A level ZenTao doesn't name stays as it came.
    expect(facetLabel(l, BoardFacetKind.severity, '9'), '9');
  });

  test('the full name is still there for tooltips', () {
    expect(l.ticketPriorityName(1, l.priorityUrgent), 'Priority 1, Urgent');
    expect(l.ticketSeverityName(1, 'Critical'), 'Severity 1, Critical');
  });
}
