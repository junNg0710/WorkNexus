import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:json_annotation/json_annotation.dart';

import '../../database/database.dart';
import '../../domain/entities/account.dart';
import '../../domain/entities/activity_event.dart';
import '../../domain/entities/comment.dart';
import '../../domain/entities/project.dart';
import '../../domain/entities/provider_entity.dart';
import '../../domain/entities/ticket.dart';
import '../../domain/entities/workspace.dart';
import '../../domain/value_objects/priority.dart';
import '../../domain/value_objects/provider_type.dart';
import '../../domain/value_objects/unified_status.dart';

export 'settings_mappers.dart';

Workspace workspaceFromRow(WorkspaceRow r) => Workspace(
  id: r.id,
  name: r.name,
  shortCode: r.shortCode,
  colorValue: r.colorValue,
  iconKey: r.iconKey,
  isPersonal: r.isPersonal,
);

WorkspacesCompanion workspaceToCompanion(Workspace w, int order) =>
    WorkspacesCompanion.insert(
      id: w.id,
      name: w.name,
      shortCode: w.shortCode,
      colorValue: w.colorValue,
      iconKey: Value(w.iconKey),
      isPersonal: Value(w.isPersonal),
      sortOrder: Value(order),
    );

Account accountFromRow(AccountRow r) => Account(
  id: r.id,
  workspaceId: r.workspaceId,
  providerType: ProviderType.byId(r.providerType),
  handle: r.handle,
  baseUrl: r.baseUrl,
  credentialsRef: r.credentialsRef,
);

AccountsCompanion accountToCompanion(Account a) => AccountsCompanion.insert(
  id: a.id,
  workspaceId: a.workspaceId,
  providerType: a.providerType.name,
  handle: a.handle,
  baseUrl: Value(a.baseUrl),
  credentialsRef: Value(a.credentialsRef),
);

Project projectFromRow(ProjectRow r) => Project(
  id: r.id,
  accountId: r.accountId,
  name: r.name,
  externalId: r.externalId,
);

ProjectsCompanion projectToCompanion(Project p) => ProjectsCompanion.insert(
  id: p.id,
  accountId: p.accountId,
  name: p.name,
  externalId: Value(p.externalId),
);

Ticket ticketFromRow(TicketRow r) => Ticket(
  id: r.id,
  accountId: r.accountId,
  projectId: r.projectId,
  providerType: ProviderType.byId(r.providerType),
  externalKey: r.externalKey,
  externalType: r.externalType,
  title: r.title,
  body: r.body,
  priority: Priority.fromLevel(r.priorityLevel),
  status: UnifiedStatus.byId(r.statusNorm),
  providerStatus: r.providerStatus,
  labels: decodeLabels(r.labelsJson),
  assignee: r.assignee,
  url: r.url,
  severity: r.severity,
  createdAt: r.createdAt,
  updatedAt: r.updatedAt,
  providerEntity: decodeProviderEntity(r.providerEntityJson),
  sourceHash: r.sourceHash,
);

TicketsCompanion ticketToCompanion(Ticket t) => TicketsCompanion.insert(
  id: t.id,
  accountId: t.accountId,
  projectId: t.projectId,
  providerType: t.providerType.name,
  externalKey: t.externalKey,
  externalType: Value(t.externalType),
  title: t.title,
  body: t.body,
  priorityLevel: t.priority.level,
  statusNorm: t.status.name,
  providerStatus: t.providerStatus,
  labelsJson: Value(encodeLabels(t.labels)),
  assignee: Value(t.assignee),
  url: Value(t.url),
  severity: Value(t.severity),
  createdAt: Value(t.createdAt),
  updatedAt: Value(t.updatedAt),
  providerEntityJson: Value(encodeProviderEntity(t.providerEntity)),
  sourceHash: t.sourceHash,
);

/// [value] as drift reads it back: drift keeps a `DateTime` as whole unix
/// seconds and returns it in local time, so an entity about to be written
/// compares equal to its stored row only once its timestamps are rounded the
/// same way.
DateTime storedDateTime(DateTime value) => DateTime.fromMillisecondsSinceEpoch(
  (value.millisecondsSinceEpoch ~/ 1000) * 1000,
);

DateTime? storedDateTimeOrNull(DateTime? value) =>
    value == null ? null : storedDateTime(value);

/// [t] as it will read back once written — what to compare a stored row
/// against before writing, so a sync that brings nothing new skips the write
/// (and the re-render every write causes).
Ticket ticketAsStored(Ticket t) => t.copyWith(
  createdAt: storedDateTimeOrNull(t.createdAt),
  updatedAt: storedDateTimeOrNull(t.updatedAt),
);

/// See [ticketAsStored].
Comment commentAsStored(Comment c) =>
    c.copyWith(createdAt: storedDateTime(c.createdAt));

/// See [ticketAsStored].
ActivityEvent activityAsStored(ActivityEvent e) =>
    e.copyWith(at: storedDateTime(e.at));

Comment commentFromRow(CommentRow r) => Comment(
  id: r.id,
  ticketId: r.ticketId,
  authorName: r.authorName,
  body: r.body,
  createdAt: r.createdAt,
  origin: CommentOrigin.values.firstWhere(
    (o) => o.name == r.origin,
    orElse: () => CommentOrigin.provider,
  ),
  synced: r.synced,
  attachments: decodeAttachments(r.attachmentsJson),
);

CommentsCompanion commentToCompanion(Comment c) => CommentsCompanion.insert(
  id: c.id,
  ticketId: c.ticketId,
  authorName: c.authorName,
  body: c.body,
  createdAt: c.createdAt,
  origin: Value(c.origin.name),
  synced: Value(c.synced),
  attachmentsJson: Value(encodeAttachments(c.attachments)),
);

ActivityEvent activityFromRow(ActivityRow r) => ActivityEvent(
  id: r.id,
  ticketId: r.ticketId,
  actor: r.actor,
  action: r.action,
  at: r.at,
  detail: r.detail,
  attachments: r.attachmentsJson == null
      ? const []
      : decodeLabels(r.attachmentsJson!),
);

ActivitiesCompanion activityToCompanion(ActivityEvent e) =>
    ActivitiesCompanion.insert(
      id: e.id,
      ticketId: e.ticketId,
      actor: e.actor,
      action: e.action,
      at: e.at,
      detail: Value(e.detail),
      attachmentsJson: Value(
        e.attachments.isEmpty ? null : encodeLabels(e.attachments),
      ),
    );

TicketProviderEntity? decodeProviderEntity(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) return null;
    return TicketProviderEntity.fromJson(Map<String, dynamic>.from(decoded));
  } on FormatException {
    return null;
  } on CheckedFromJsonException {
    return null;
  }
}

String? encodeProviderEntity(TicketProviderEntity? entity) =>
    entity == null ? null : jsonEncode(entity.toJson());

List<TicketAttachment> decodeAttachments(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return [
      for (final e in decoded)
        if (e is Map) TicketAttachment.fromJson(Map<String, dynamic>.from(e)),
    ];
  } on FormatException {
    return const [];
  } on CheckedFromJsonException {
    return const [];
  }
}

String? encodeAttachments(List<TicketAttachment> files) =>
    files.isEmpty ? null : jsonEncode([for (final f in files) f.toJson()]);
