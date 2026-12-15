import 'package:json_annotation/json_annotation.dart';

export 'zentao_container_models.dart';

part 'zentao_models.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// JSON DTOs for the ZenTao REST v1 API (deserialize-only). ZenTao's payloads are
// loosely typed — numbers arrive as ints or strings, `assignedTo`/`actor` as a
// bare string or an `{account, realname}` object, and `actions` as a list or an
// id-keyed map — so union-shaped fields stay `Object?` (read leniently via the
// helpers in `zentao_normalize.dart`) and numeric fields go through [zentaoInt].
// These DTOs never leave the data layer (rule 3.3): the adapter maps them to
// domain entities at the boundary.
// ─────────────────────────────────────────────────────────────────────────────

/// Lenient int parse: accepts `int`, `num`, or numeric `String` (ZenTao mixes).
int? zentaoInt(Object? v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString());
}

/// ZenTao hours arrive as a number or a numeric string (`"2.5"`).
double? zentaoDouble(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

/// ZenTao returns `actions` as a JSON array or an id-keyed object; normalize
/// both to a chronologically-sorted list of [ZenTaoAction].
List<ZenTaoAction> zentaoActions(Object? raw) {
  final List<Object?> values;
  if (raw is List) {
    values = raw;
  } else if (raw is Map) {
    values = raw.values.toList()
      ..sort((a, b) {
        final ai = a is Map ? (zentaoInt(a['id']) ?? 0) : 0;
        final bi = b is Map ? (zentaoInt(b['id']) ?? 0) : 0;
        return ai.compareTo(bi);
      });
  } else {
    return const [];
  }
  return [
    for (final e in values)
      if (e is Map) ZenTaoAction.fromJson(Map<String, dynamic>.from(e)),
  ];
}

/// A parent task's `children` — a list, or an id-keyed object — in id order.
List<ZenTaoEntity> zentaoChildren(Object? raw) {
  final values = switch (raw) {
    final List<Object?> list => list,
    final Map<Object?, Object?> map => map.values.toList(),
    _ => const <Object?>[],
  };
  return [
    for (final e in values)
      if (e is Map) ZenTaoEntity.fromJson(Map<String, dynamic>.from(e)),
  ]..sort((a, b) => (zentaoInt(a.id) ?? 0).compareTo(zentaoInt(b.id) ?? 0));
}

/// ZenTao returns `files` as an id-keyed object (`{ "7931": {...}, ... }`),
/// or as a plain list; normalize both to a list, ordered by ascending id
/// (upload order).
List<ZenTaoFile> zentaoFiles(Object? raw) {
  final values = switch (raw) {
    final List<Object?> list => list,
    final Map<Object?, Object?> map => map.values,
    _ => const <Object?>[],
  };
  final entries =
      <Map<String, dynamic>>[
        for (final v in values)
          if (v is Map) Map<String, dynamic>.from(v),
      ]..sort((a, b) {
        final ai = zentaoInt(a['id']) ?? 0;
        final bi = zentaoInt(b['id']) ?? 0;
        return ai.compareTo(bi);
      });
  return [for (final e in entries) ZenTaoFile.fromJson(e)];
}

/// A file attached to a ZenTao object (`bug.files[<id>]`) or to one comment
/// on it (`action.files[<id>]`).
@JsonSerializable(createToJson: false)
class ZenTaoFile {
  const ZenTaoFile({
    this.id,
    this.title,
    this.name,
    this.extension,
    this.size,
    this.url,
    this.webPath,
    this.addedBy,
    this.addedDate,
    this.extra,
  });

  final Object? id;
  final Object? title;
  final Object? name;
  final Object? extension;
  @JsonKey(fromJson: zentaoInt)
  final int? size;
  final Object? url;

  /// The file's static path under the web root (`/zentao/data/upload/…`).
  final Object? webPath;
  final Object? addedBy;
  final Object? addedDate;

  /// `editor` marks an image pasted into rich text, not attached beside it.
  final Object? extra;

  factory ZenTaoFile.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoFileFromJson(json);
}

/// `POST /tokens` → `{ token }`. The token doubles as the `zentaosid` session id.
@JsonSerializable(createToJson: false)
class ZenTaoTokenResponse {
  const ZenTaoTokenResponse({this.token});
  final String? token;
  factory ZenTaoTokenResponse.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoTokenResponseFromJson(json);
}

/// A user that a ticket can be (re)assigned to (`GET /users`).
@JsonSerializable(createToJson: false)
class ZenTaoUser {
  const ZenTaoUser({this.account, this.realname});
  final String? account;
  final String? realname;
  factory ZenTaoUser.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoUserFromJson(json);
}

/// `GET /users` → `{ users: [...] }`.
@JsonSerializable(createToJson: false)
class ZenTaoUsersResponse {
  const ZenTaoUsersResponse({required this.users});
  @JsonKey(defaultValue: <ZenTaoUser>[])
  final List<ZenTaoUser> users;
  factory ZenTaoUsersResponse.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoUsersResponseFromJson(json);
}

/// `GET /products/{id}/bugs` → `{ total, bugs: [...] }`.
class ZenTaoProductBugsResponse {
  const ZenTaoProductBugsResponse({required this.total, required this.bugs});

  final int total;
  final List<ZenTaoEntity> bugs;

  factory ZenTaoProductBugsResponse.fromJson(Map<String, dynamic> json) {
    final rawBugs = json['bugs'];
    return ZenTaoProductBugsResponse(
      total: zentaoInt(json['total']) ?? 0,
      bugs: [
        if (rawBugs is List)
          for (final bug in rawBugs)
            if (bug is Map)
              ZenTaoEntity.fromJson(Map<String, dynamic>.from(bug)),
      ],
    );
  }
}

/// A ZenTao execution (sprint/iteration) from `GET /projects/{id}/executions`.
class ZenTaoExecution {
  const ZenTaoExecution({required this.id, required this.name});

  final String id;
  final String name;

  factory ZenTaoExecution.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final name = (json['name'] ?? json['title'])?.toString() ?? id;
    return ZenTaoExecution(id: id, name: name);
  }
}

/// `GET /projects/{id}/executions` → `{ total, executions: [...] }`.
class ZenTaoExecutionsResponse {
  const ZenTaoExecutionsResponse({
    required this.total,
    required this.executions,
  });

  final int total;
  final List<ZenTaoExecution> executions;

  factory ZenTaoExecutionsResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['executions'];
    return ZenTaoExecutionsResponse(
      total: zentaoInt(json['total']) ?? 0,
      executions: [
        if (raw is List)
          for (final e in raw)
            if (e is Map)
              ZenTaoExecution.fromJson(Map<String, dynamic>.from(e)),
      ],
    );
  }
}

/// One page of the classic `execution-task-…json` view → `{ tasks, pager }`.
class ZenTaoExecutionTasksResponse {
  const ZenTaoExecutionTasksResponse({
    required this.total,
    required this.tasks,
  });

  /// How many tasks the view holds across every page (`pager.recTotal`).
  final int total;

  /// The page's tasks, each parent followed by its subtasks.
  final List<ZenTaoEntity> tasks;

  factory ZenTaoExecutionTasksResponse.fromClassicView(
    Map<String, dynamic> view,
  ) {
    final tasks = <ZenTaoEntity>[];
    void collect(Object? raw) {
      final entries = switch (raw) {
        List() => raw,
        Map() => raw.values,
        _ => const [],
      };
      for (final t in entries) {
        if (t is! Map) continue;
        tasks.add(ZenTaoEntity.fromJson(Map<String, dynamic>.from(t)));
        collect(t['children']);
      }
    }

    collect(view['tasks']);
    final pager = view['pager'];
    return ZenTaoExecutionTasksResponse(
      total:
          (pager is Map ? zentaoInt(pager['recTotal']) : null) ?? tasks.length,
      tasks: tasks,
    );
  }
}

/// One entry in a ticket's action/history collection.
@JsonSerializable(createToJson: false)
class ZenTaoAction {
  const ZenTaoAction({
    this.id,
    this.action,
    this.actor,
    this.comment,
    this.date,
    this.extra,
    this.files = const [],
  });

  final Object? id;
  final Object? action;
  final Object? actor; // String | { account, realname }
  final Object? comment;
  final Object? date;
  final Object? extra; // String | object (assignee / resolution / …)

  /// Files of this entry alone: the ones attached to a comment are listed
  /// here and not under the ticket's own `files`.
  @JsonKey(fromJson: zentaoFiles)
  final List<ZenTaoFile> files;

  factory ZenTaoAction.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoActionFromJson(json);

  String get actionType => action?.toString().toLowerCase() ?? '';
  String get commentText => comment?.toString() ?? '';
}

/// A ZenTao bug / task / story object. Fields differ by kind (title vs name,
/// steps vs desc vs spec) and are read leniently by `normalizeZenTao`.
@JsonSerializable(createToJson: false)
class ZenTaoEntity {
  const ZenTaoEntity({
    this.id,
    this.title,
    this.name,
    this.steps,
    this.desc,
    this.description,
    this.spec,
    this.status,
    this.resolution,
    this.type,
    this.os,
    this.browser,
    this.pri,
    this.confirmed,
    this.severity,
    this.keywords,
    this.assignedTo,
    this.openedBy,
    this.openedDate,
    this.openedBuild,
    this.assignedDate,
    this.deadline,
    this.resolvedBy,
    this.resolvedDate,
    this.resolvedBuild,
    this.closedBy,
    this.closedDate,
    this.lastEditedBy,
    this.lastEditedDate,
    this.productName,
    this.projectName,
    this.executionName,
    this.storyTitle,
    this.parent,
    this.isParent,
    this.parentName,
    this.children = const [],
    this.estimate,
    this.consumed,
    this.left,
    this.realStarted,
    this.estStarted,
    this.fromBug,
    this.finishedBy,
    this.finishedDate,
    this.taskName,
    this.planName,
    this.product,
    this.project,
    this.execution,
    this.branch,
    this.module,
    this.story,
    this.task,
    this.plan,
    this.activatedCount,
    this.files = const [],
    this.actions = const [],
  });

  final Object? id;
  final Object? title;
  final Object? name;
  final Object? steps;
  final Object? desc;
  final Object? description;
  final Object? spec;
  final Object? status;
  final Object? resolution;
  final Object? type;
  final Object? os;
  final Object? browser;
  @JsonKey(fromJson: zentaoInt)
  final int? pri;
  @JsonKey(fromJson: zentaoInt)
  final int? confirmed;
  @JsonKey(fromJson: zentaoInt)
  final int? severity;
  final Object? keywords;
  final Object? assignedTo; // String | { account, realname }
  final Object? openedBy;
  final Object? openedDate;
  final Object? openedBuild;
  final Object? assignedDate;
  final Object? deadline;
  final Object? resolvedBy;
  final Object? resolvedDate;
  final Object? resolvedBuild;
  final Object? closedBy;
  final Object? closedDate;
  final Object? lastEditedBy;
  final Object? lastEditedDate;
  final Object? productName;
  final Object? projectName;
  final Object? executionName;
  final Object? storyTitle;

  /// A task's parent task id: > 0 on a subtask (0 none, -1 a parent itself).
  @JsonKey(fromJson: zentaoInt)
  final int? parent;

  /// 1 on a parent task (ZenTao 20+; 18.x marks one with `parent` -1).
  @JsonKey(fromJson: zentaoInt)
  final int? isParent;

  /// The parent task's name, given with a subtask's detail.
  final Object? parentName;

  /// A parent task's subtasks, given with its detail.
  @JsonKey(fromJson: zentaoChildren)
  final List<ZenTaoEntity> children;

  /// A task's hours: estimated, logged so far, and left.
  @JsonKey(fromJson: zentaoDouble)
  final double? estimate;
  @JsonKey(fromJson: zentaoDouble)
  final double? consumed;
  @JsonKey(fromJson: zentaoDouble)
  final double? left;

  /// When work on a task really started (`0000-00-00 …` until it is).
  final Object? realStarted;

  /// A task's planned start, its source bug (a task made from a bug), and who
  /// finished it when.
  final Object? estStarted;
  final Object? fromBug;
  final Object? finishedBy;
  final Object? finishedDate;
  final Object? taskName;
  final Object? planName;
  final Object? product;
  final Object? project;
  final Object? execution;
  final Object? branch;
  final Object? module;
  final Object? story;
  final Object? task;
  final Object? plan;
  @JsonKey(fromJson: zentaoInt)
  final int? activatedCount;
  @JsonKey(fromJson: zentaoFiles)
  final List<ZenTaoFile> files;
  @JsonKey(fromJson: zentaoActions)
  final List<ZenTaoAction> actions;

  factory ZenTaoEntity.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoEntityFromJson(json);

  /// The ZenTao id as a string (`''` when absent).
  String get idString => id?.toString() ?? '';

  /// The first non-empty of the product/project/execution name candidates.
  String get scopeName =>
      (productName ??
              projectName ??
              executionName ??
              product ??
              project ??
              execution ??
              '')
          .toString();
}

/// One `{ total, <bugs|tasks|stories>: [...] }` group inside the `GET /user`
/// (assigned-to-me) response. The list key varies by kind, so this reads the
/// first list value in the group rather than a fixed key.
class ZenTaoAssignedGroup {
  const ZenTaoAssignedGroup({required this.total, required this.items});
  final int total;
  final List<ZenTaoEntity> items;

  factory ZenTaoAssignedGroup.fromJson(Map<String, dynamic> json) {
    final lists = json.values.whereType<List<Object?>>();
    final list = lists.isEmpty ? const <Object?>[] : lists.first;
    return ZenTaoAssignedGroup(
      total: zentaoInt(json['total']) ?? 0,
      items: [
        for (final e in list)
          if (e is Map) ZenTaoEntity.fromJson(Map<String, dynamic>.from(e)),
      ],
    );
  }
}

/// `GET /user?type=assignedTo&fields=<bug|task|story>` →
/// `{ profile, bug: {...}, task: {...}, story: {...} }`.
@JsonSerializable(createToJson: false)
class ZenTaoAssignedResponse {
  const ZenTaoAssignedResponse({this.bug, this.task, this.story});
  final ZenTaoAssignedGroup? bug;
  final ZenTaoAssignedGroup? task;
  final ZenTaoAssignedGroup? story;

  factory ZenTaoAssignedResponse.fromJson(Map<String, dynamic> json) =>
      _$ZenTaoAssignedResponseFromJson(json);

  /// The group for a ZenTao `fields` value (`bug` / `task` / `story`).
  ZenTaoAssignedGroup? groupFor(String field) => switch (field) {
    'bug' => bug,
    'task' => task,
    'story' => story,
    _ => null,
  };
}
