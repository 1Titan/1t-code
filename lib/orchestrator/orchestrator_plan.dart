import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;

/// Execution phase of an orchestration session.
///
/// Every orchestrator session starts in [planning]: the coordinator must
/// research, design the architecture, and submit a complete plan through
/// `orchestrator_plan` before any worker may be spawned. Once a valid plan is
/// accepted the phase becomes [executing].
enum OrchestratorPlanPhase {
  /// No plan proposal has been submitted yet (coordinator + planners research
  /// and draft ideas).
  planning,

  /// At least one valid proposal exists and is waiting for the coordinator to
  /// iterate / merge and explicitly approve it.
  pendingApproval,

  /// The coordinator approved the plan; regular coding workers may now be
  /// spawned.
  executing,
}

/// Lifecycle status of an [OrchestratorPlan] record.
enum OrchestratorPlanStatus {
  draft,
  proposed,
  approved;

  static OrchestratorPlanStatus parse(Object? raw) {
    if (raw is! String) return OrchestratorPlanStatus.proposed;
    final key = raw.trim().toLowerCase();
    for (final value in values) {
      if (value.name == key) return value;
    }
    return OrchestratorPlanStatus.proposed;
  }
}

/// Verdict returned by a QA reviewer for a PLAN + SPEC proposal.
enum OrchestratorReviewVerdict {
  pass,
  fail;

  /// Parses `pass`/`passed`/`通过` into [pass]; anything else is [fail].
  static OrchestratorReviewVerdict parse(Object? raw) {
    if (raw is String) {
      final key = raw.trim().toLowerCase();
      if (key == 'pass' || key == 'passed' || key == '通过') {
        return OrchestratorReviewVerdict.pass;
      }
    }
    return OrchestratorReviewVerdict.fail;
  }

  /// Strict parser accepting only `pass` or `fail` (case-insensitive).
  static OrchestratorReviewVerdict? tryParseStrict(Object? raw) {
    if (raw is! String) return null;
    switch (raw.trim().toLowerCase()) {
      case 'pass':
      case 'passed':
        return OrchestratorReviewVerdict.pass;
      case 'fail':
      case 'failed':
        return OrchestratorReviewVerdict.fail;
    }
    return null;
  }
}

/// One QA review record produced by a read-only QA reviewer (质量编排).
///
/// A review passes only when `verdict == pass` **and** `score` reaches
/// [passThreshold]. The coordinator's `approve` requires at least one passing
/// review of the PLAN + SPEC before coding workers may be spawned.
@immutable
class OrchestratorPlanReview {
  OrchestratorPlanReview({
    required this.version,
    required this.reviewer,
    required this.score,
    required this.verdict,
    List<String> issues = const [],
    this.note = '',
  }) : issues = List.unmodifiable(issues);

  /// Minimum score (0-100) a `pass` review must reach.
  static const int passThreshold = 70;

  /// 1-based review sequence number inside the gate.
  final int version;

  /// QA reviewer name (`qa-…` member or `指挥官`).
  final String reviewer;

  /// Quality score in `0..100`.
  final int score;

  final OrchestratorReviewVerdict verdict;

  /// Concrete problems found in PLAN/SPEC (empty when clean).
  final List<String> issues;

  /// Optional iteration feedback / rationale.
  final String note;

  bool get passed =>
      verdict == OrchestratorReviewVerdict.pass && score >= passThreshold;

  String get summary =>
      'QA v$version @$reviewer ${verdict.name} $score分'
      '（阈值 $passThreshold）'
      '${issues.isEmpty ? '' : '｜问题 ${issues.length} 项：${issues.join('；')}'}'
      '${note.isEmpty ? '' : '｜$note'}';

  Map<String, Object?> toJson() => {
    'version': version,
    'reviewer': reviewer,
    'score': score,
    'verdict': verdict.name,
    if (issues.isNotEmpty) 'issues': issues,
    if (note.isNotEmpty) 'note': note,
  };

  factory OrchestratorPlanReview.fromJson(Map<Object?, Object?> json) {
    final rawScore = json['score'];
    final score = rawScore is num
        ? rawScore.round()
        : (int.tryParse('${rawScore ?? ''}') ?? 0);
    final rawIssues = json['issues'];
    final issues = <String>[];
    if (rawIssues is List) {
      for (final item in rawIssues) {
        if (item is String && item.trim().isNotEmpty) issues.add(item.trim());
      }
    } else if (rawIssues is String && rawIssues.trim().isNotEmpty) {
      issues.add(rawIssues.trim());
    }
    return OrchestratorPlanReview(
      version: (json['version'] as num?)?.toInt() ?? 1,
      reviewer: OrchestratorPlan._trimmed(json['reviewer']),
      score: score,
      verdict: OrchestratorReviewVerdict.parse(json['verdict']),
      issues: issues,
      note: OrchestratorPlan._trimmed(json['note']),
    );
  }

  static OrchestratorPlanReview? tryParse(Object? raw) {
    try {
      Map<Object?, Object?> map;
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is! Map) return null;
        map = decoded.cast<Object?, Object?>();
      } else if (raw is Map) {
        map = raw.cast<Object?, Object?>();
      } else {
        return null;
      }
      return OrchestratorPlanReview.fromJson(map);
    } on FormatException {
      return null;
    }
  }
}

/// One unit of work inside an [OrchestratorPlan].
@immutable
class OrchestratorPlanTask {
  const OrchestratorPlanTask({
    required this.id,
    required this.title,
    required this.role,
    this.dependsOn = const [],
    this.deliverable,
  });

  /// Stable task id referenced by `dependsOn` and worker briefs (e.g. `T1`).
  final String id;
  final String title;
  final String role;

  /// Ids of tasks that must finish before this one.
  final List<String> dependsOn;

  /// Expected concrete artifact for this task, when specified.
  final String? deliverable;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'role': role,
    if (dependsOn.isNotEmpty) 'dependsOn': dependsOn,
    if (deliverable != null && deliverable!.isNotEmpty)
      'deliverable': deliverable,
  };

  /// Parses one raw task map. Missing ids are normalized by
  /// [OrchestratorPlan.fromJson] (it owns positional numbering).
  factory OrchestratorPlanTask.fromJson(Map<Object?, Object?> json) {
    final rawDeps = json['dependsOn'] ?? json['depends_on'];
    final deps = <String>[
      if (rawDeps is List)
        for (final d in rawDeps)
          if (d is String && d.trim().isNotEmpty) d.trim(),
    ];
    final rawDeliverable = json['deliverable'];
    final deliverable = rawDeliverable is String ? rawDeliverable.trim() : '';
    return OrchestratorPlanTask(
      id: _trimmed(json['id']),
      title: _trimmed(json['title']),
      role: _trimmed(json['role']),
      dependsOn: List.unmodifiable(deps),
      deliverable: deliverable.isEmpty ? null : deliverable,
    );
  }

  OrchestratorPlanTask copyWith({
    String? id,
    String? title,
    String? role,
    List<String>? dependsOn,
    String? deliverable,
  }) => OrchestratorPlanTask(
    id: id ?? this.id,
    title: title ?? this.title,
    role: role ?? this.role,
    dependsOn: dependsOn ?? this.dependsOn,
    deliverable: deliverable ?? this.deliverable,
  );

  static String _trimmed(Object? raw) => raw is String ? raw.trim() : '';
}

/// One immutable plan proposal recorded during the planning phase.
///
/// Multiple planners (and the coordinator) may each submit proposals; the
/// coordinator iterates on them and finally merges/approves one plan.
@immutable
class OrchestratorPlanProposal {
  OrchestratorPlanProposal({
    required this.version,
    required this.author,
    required this.goal,
    required this.architecture,
    required List<OrchestratorPlanTask> tasks,
    this.acceptance = '',
    this.plan = '',
    this.spec = '',
    this.note = '',
    String? summary,
  }) : tasks = List.unmodifiable(tasks),
       summary = summary ?? _defaultSummary(goal, tasks, acceptance);

  /// 1-based proposal sequence number inside the gate.
  final int version;

  /// Member name that submitted this proposal (`指挥官` for the coordinator).
  final String author;
  final String goal;
  final String architecture;
  final List<OrchestratorPlanTask> tasks;
  final String acceptance;

  /// PLAN 计划正文 (lands in `docs/PLAN.md` or an equivalent file).
  final String plan;

  /// SPEC 规格正文 (lands in `docs/SPEC.md` or an equivalent file).
  final String spec;

  /// Optional iteration feedback / rationale attached by the author.
  final String note;

  /// One-line summary used in tool output, board events, and board posts.
  final String summary;

  Map<String, Object?> toJson() => {
    'version': version,
    'author': author,
    'goal': goal,
    'architecture': architecture,
    'tasks': [for (final t in tasks) t.toJson()],
    if (acceptance.isNotEmpty) 'acceptance': acceptance,
    if (plan.isNotEmpty) 'plan': plan,
    if (spec.isNotEmpty) 'spec': spec,
    if (note.isNotEmpty) 'note': note,
    if (summary.isNotEmpty) 'summary': summary,
  };

  factory OrchestratorPlanProposal.fromJson(Map<Object?, Object?> json) {
    final rawTasks = json['tasks'];
    final parsed = <OrchestratorPlanTask>[];
    if (rawTasks is List) {
      for (final item in rawTasks) {
        if (item is Map) {
          parsed.add(
            OrchestratorPlanTask.fromJson(item.cast<Object?, Object?>()),
          );
        }
      }
    }
    return OrchestratorPlanProposal(
      version: (json['version'] as num?)?.toInt() ?? 1,
      author: OrchestratorPlan._trimmed(json['author']),
      goal: OrchestratorPlan._trimmed(json['goal']),
      architecture: OrchestratorPlan._trimmed(json['architecture']),
      tasks: parsed,
      acceptance: OrchestratorPlan._trimmed(json['acceptance']),
      plan: OrchestratorPlan._trimmed(json['plan']),
      spec: OrchestratorPlan._trimmed(json['spec']),
      note: OrchestratorPlan._trimmed(json['note']),
      summary: OrchestratorPlan._trimmed(json['summary']).isEmpty
          ? null
          : OrchestratorPlan._trimmed(json['summary']),
    );
  }

  /// Builds a proposal from a full [OrchestratorPlan].
  factory OrchestratorPlanProposal.fromPlan(
    OrchestratorPlan plan, {
    required int version,
    required String author,
    String note = '',
  }) => OrchestratorPlanProposal(
    version: version,
    author: author,
    goal: plan.goal,
    architecture: plan.architecture,
    tasks: plan.tasks,
    acceptance: plan.acceptance,
    plan: plan.plan,
    spec: plan.spec,
    note: note,
  );

  OrchestratorPlan toPlan() => OrchestratorPlan(
    goal: goal,
    architecture: architecture,
    tasks: tasks,
    acceptance: acceptance,
    plan: plan,
    spec: spec,
  );

  static String _defaultSummary(
    String goal,
    List<OrchestratorPlanTask> tasks,
    String acceptance,
  ) {
    final taskList = tasks.map((t) => '${t.id} ${t.title}').join('、');
    return '目标：$goal｜任务 ${tasks.length} 项：$taskList'
        '${acceptance.isEmpty ? '' : '｜验收：$acceptance'}';
  }
}

/// Concise, verifiable orchestration plan persisted in the board log.
@immutable
class OrchestratorPlan {
  OrchestratorPlan({
    required this.goal,
    required this.architecture,
    required List<OrchestratorPlanTask> tasks,
    this.acceptance = '',
    this.plan = '',
    this.spec = '',
    this.version = 1,
    this.status = OrchestratorPlanStatus.proposed,
    this.author = defaultAuthor,
    List<OrchestratorPlanProposal> proposals = const [],
  }) : tasks = List.unmodifiable(tasks),
       proposals = List.unmodifiable(proposals);

  /// Default author recorded when none was supplied.
  static const defaultAuthor = '指挥官';

  final String goal;
  final String architecture;
  final List<OrchestratorPlanTask> tasks;
  final String acceptance;

  /// PLAN 计划正文 (implementation plan; lands in `docs/PLAN.md`).
  final String plan;

  /// SPEC 规格正文 (contracts, interfaces, acceptance; lands in `docs/SPEC.md`).
  final String spec;

  /// Plan revision number (equals the number of proposals when approved).
  final int version;

  /// Lifecycle status: proposed proposals await [OrchestratorPlanGate.approve],
  /// approved plans unlock worker spawning.
  final OrchestratorPlanStatus status;

  /// Author of this plan revision (`指挥官` for the coordinator).
  final String author;

  /// Full iteration history of proposals leading to this plan.
  final List<OrchestratorPlanProposal> proposals;

  bool get isApproved => status == OrchestratorPlanStatus.approved;

  OrchestratorPlan copyWith({
    String? goal,
    String? architecture,
    List<OrchestratorPlanTask>? tasks,
    String? acceptance,
    String? plan,
    String? spec,
    int? version,
    OrchestratorPlanStatus? status,
    String? author,
    List<OrchestratorPlanProposal>? proposals,
  }) => OrchestratorPlan(
    goal: goal ?? this.goal,
    architecture: architecture ?? this.architecture,
    tasks: tasks ?? this.tasks,
    acceptance: acceptance ?? this.acceptance,
    plan: plan ?? this.plan,
    spec: spec ?? this.spec,
    version: version ?? this.version,
    status: status ?? this.status,
    author: author ?? this.author,
    proposals: proposals ?? this.proposals,
  );

  Map<String, Object?> toJson() => {
    'goal': goal,
    'architecture': architecture,
    'tasks': [for (final t in tasks) t.toJson()],
    if (acceptance.isNotEmpty) 'acceptance': acceptance,
    if (plan.isNotEmpty) 'plan': plan,
    if (spec.isNotEmpty) 'spec': spec,
    'version': version,
    'status': status.name,
    if (author.isNotEmpty) 'author': author,
    if (proposals.isNotEmpty)
      'proposals': [for (final p in proposals) p.toJson()],
  };

  String toJsonString() => jsonEncode(toJson());

  /// Parses [raw] (a `Map` or JSON string). Tasks without explicit ids get
  /// positional ids `T1`, `T2`, ... (skipping ids already in use).
  factory OrchestratorPlan.fromJson(Object? raw) {
    final Map<Object?, Object?> map;
    if (raw is String) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        throw const FormatException('OrchestratorPlan JSON must be an object');
      }
      map = decoded.cast<Object?, Object?>();
    } else if (raw is Map) {
      map = raw.cast<Object?, Object?>();
    } else {
      throw const FormatException('OrchestratorPlan must be a JSON object');
    }

    final goal = _trimmed(map['goal']);
    final architecture = _trimmed(map['architecture']);
    final acceptance = _trimmed(map['acceptance']);
    final plan = _trimmed(map['plan']);
    final spec = _trimmed(map['spec']);

    final rawTasks = map['tasks'];
    if (rawTasks != null && rawTasks is! List) {
      throw const FormatException('OrchestratorPlan tasks must be a list');
    }
    final parsed = <OrchestratorPlanTask>[];
    if (rawTasks is List) {
      for (final item in rawTasks) {
        if (item is! Map) {
          throw const FormatException('Each OrchestratorPlan task must be an object');
        }
        parsed.add(
          OrchestratorPlanTask.fromJson(item.cast<Object?, Object?>()),
        );
      }
    }

    final usedIds = {
      for (final t in parsed)
        if (t.id.isNotEmpty) t.id,
    };
    var nextIndex = 1;
    final tasks = <OrchestratorPlanTask>[];
    for (final t in parsed) {
      if (t.id.isNotEmpty) {
        tasks.add(t);
        continue;
      }
      String id;
      do {
        id = 'T$nextIndex';
        nextIndex++;
      } while (usedIds.contains(id));
      usedIds.add(id);
      tasks.add(t.copyWith(id: id));
    }

    final rawStatus = map['status'];
    // Legacy persisted `plan` events predate status tracking and were always
    // accepted plans, so a missing status means approved.
    final status = rawStatus is String
        ? OrchestratorPlanStatus.parse(rawStatus)
        : OrchestratorPlanStatus.approved;
    final proposals = <OrchestratorPlanProposal>[];
    if (map['proposals'] is List) {
      for (final item in map['proposals'] as List) {
        if (item is Map) {
          proposals.add(
            OrchestratorPlanProposal.fromJson(item.cast<Object?, Object?>()),
          );
        }
      }
    }
    final rawVersion = (map['version'] as num?)?.toInt();
    final author = _trimmed(map['author']);

    return OrchestratorPlan(
      goal: goal,
      architecture: architecture,
      tasks: tasks,
      acceptance: acceptance,
      plan: plan,
      spec: spec,
      version: rawVersion == null || rawVersion < 1 ? 1 : rawVersion,
      status: status,
      author: author.isEmpty ? defaultAuthor : author,
      proposals: proposals,
    );
  }

  /// Best-effort [fromJson] that returns `null` on malformed input.
  static OrchestratorPlan? tryParse(Object? raw) {
    try {
      return OrchestratorPlan.fromJson(raw);
    } on FormatException {
      return null;
    }
  }

  /// Validation errors for this plan; empty when the plan is acceptable.
  List<String> validate() {
    final errors = <String>[];
    if (goal.trim().isEmpty) errors.add('goal 不能为空');
    if (architecture.trim().isEmpty) errors.add('architecture 不能为空');
    if (tasks.isEmpty) {
      errors.add('tasks 不能为空（至少需要一个任务）');
    }
    final ids = <String>{};
    for (var i = 0; i < tasks.length; i++) {
      final task = tasks[i];
      final taskId = task.id.trim();
      if (taskId.isEmpty) {
        errors.add('tasks[$i] 缺少 id');
      } else if (!ids.add(taskId)) {
        errors.add('任务 id 重复：$taskId');
      }
      if (task.title.trim().isEmpty) {
        errors.add('任务 ${taskId.isEmpty ? 'tasks[$i]' : taskId} 缺少 title');
      }
    }
    for (final task in tasks) {
      for (final dep in task.dependsOn) {
        if (dep == task.id) {
          errors.add('任务 ${task.id} 不能依赖自身');
        } else if (!ids.contains(dep)) {
          errors.add('任务 ${task.id} 依赖未知任务 $dep');
        }
      }
    }
    return errors;
  }

  bool get isValid => validate().isEmpty;

  /// PLANNING-phase contract checks: PLAN (`plan`) and SPEC (`spec`) must be
  /// present before a proposal can enter the gate or be approved.
  List<String> validateForPlanning() {
    final errors = [...validate()];
    if (plan.trim().isEmpty) errors.add('plan（PLAN 计划）不能为空');
    if (spec.trim().isEmpty) errors.add('spec（SPEC 规格）不能为空');
    return errors;
  }

  bool get hasPlanAndSpec =>
      plan.trim().isNotEmpty && spec.trim().isNotEmpty;

  bool get isComplete => isValid && tasks.isNotEmpty;

  /// One-line human readable summary used in board posts and tool output.
  String get summary {
    final taskList = tasks
        .map(
          (t) =>
              '${t.id} ${t.title}${t.role.isEmpty ? '' : '（${t.role}）'}',
        )
        .join('、');
    return '目标：$goal｜任务 ${tasks.length} 项：$taskList'
        '${acceptance.isEmpty ? '' : '｜验收：$acceptance'}';
  }

  /// Finds the task that best matches a worker [nameOrRole] or [brief].
  ///
  /// Matching prefers exact id/role/title, then substring matches against the
  /// brief. Returns `null` when no task can be associated.
  OrchestratorPlanTask? matchTask({String? nameOrRole, String? brief}) {
    final name = (nameOrRole ?? '').trim().toLowerCase();
    final text = (brief ?? '').trim().toLowerCase();
    if (name.isNotEmpty) {
      for (final t in tasks) {
        if (t.id.toLowerCase() == name ||
            t.role.toLowerCase() == name ||
            t.title.toLowerCase() == name) {
          return t;
        }
      }
      for (final t in tasks) {
        if ((t.role.isNotEmpty && name.contains(t.role.toLowerCase())) ||
            (t.title.isNotEmpty && name.contains(t.title.toLowerCase()))) {
          return t;
        }
      }
    }
    if (text.isNotEmpty) {
      for (final t in tasks) {
        final id = t.id.toLowerCase();
        final role = t.role.toLowerCase();
        final title = t.title.toLowerCase();
        if (text.contains('[$id]') ||
            text.contains('task $id') ||
            text.contains('任务 $id') ||
            (role.isNotEmpty && text.contains(role)) ||
            (title.isNotEmpty && text.contains(title))) {
          return t;
        }
      }
    }
    return null;
  }

  /// Compact `[id] title — deliverable` line for worker identity notes.
  static String formatTask(OrchestratorPlanTask task) {
    final role = task.role.isEmpty ? '' : '（${task.role}）';
    final deliverable = (task.deliverable == null || task.deliverable!.isEmpty)
        ? ''
        : '，deliverable: ${task.deliverable}';
    return '[${task.id}] ${task.title}$role$deliverable';
  }

  static String _trimmed(Object? raw) => raw is String ? raw.trim() : '';
}

/// Thrown when a plan fails validation before the gate accepts it.
class OrchestratorPlanValidationException implements Exception {
  const OrchestratorPlanValidationException(this.errors);

  final List<String> errors;

  @override
  String toString() => 'OrchestratorPlan 校验失败：${errors.join('；')}';
}

/// Pure state machine for the plan-first gate:
/// `planning → pendingApproval → executing` (with reset back to `planning`).
///
/// Multiple planners (and the coordinator) submit PLAN + SPEC proposals via
/// [propose]; QA reviewers score them via [addReview]; the coordinator
/// iterates/merges and calls [approve]. Approval requires PLAN + SPEC and at
/// least one passing QA review ([OrchestratorPlanReview.passed]), and only
/// then does the gate report [OrchestratorPlanPhase.executing], unlocking
/// regular worker spawns.
class OrchestratorPlanGate {
  OrchestratorPlan? _plan;
  OrchestratorPlan? _pending;
  final List<OrchestratorPlanProposal> _proposals = [];
  final List<OrchestratorPlanReview> _reviews = [];

  /// Whether an approved plan is active (execution phase).
  bool get isPlanned => _plan != null;

  /// Whether a valid proposal is waiting for coordinator approval.
  bool get isPendingApproval => !isPlanned && _pending != null;

  /// The approved plan, or `null` until [approve].
  OrchestratorPlan? get plan => _plan;

  /// The latest valid proposal awaiting approval, or `null`.
  OrchestratorPlan? get pendingPlan => _pending;

  /// Latest plan revision (approved or pending), used for UI display.
  OrchestratorPlan? get displayPlan => _plan ?? _pending;

  /// All proposals recorded so far, in submission order.
  List<OrchestratorPlanProposal> get proposals =>
      List.unmodifiable(_proposals);

  /// All QA reviews recorded for the current proposal revision.
  List<OrchestratorPlanReview> get reviews => List.unmodifiable(_reviews);

  /// Whether at least one QA review passed (`pass` and score ≥ threshold).
  bool get hasPassingReview => _reviews.any((r) => r.passed);

  /// The latest passing QA review, or `null`.
  OrchestratorPlanReview? get passingReview {
    for (var i = _reviews.length - 1; i >= 0; i--) {
      if (_reviews[i].passed) return _reviews[i];
    }
    return null;
  }

  /// Version number the next proposal will receive.
  int get nextVersion => _proposals.length + 1;

  /// Version number the next QA review will receive.
  int get nextReviewVersion => _reviews.length + 1;

  OrchestratorPlanPhase get phase => isPlanned
      ? OrchestratorPlanPhase.executing
      : (isPendingApproval
            ? OrchestratorPlanPhase.pendingApproval
            : OrchestratorPlanPhase.planning);

  /// Validation errors for [plan]; empty when acceptable.
  List<String> validate(OrchestratorPlan plan) => plan.validate();

  /// Validation errors for a planning proposal (includes PLAN + SPEC).
  List<String> validateForPlanning(OrchestratorPlan plan) =>
      plan.validateForPlanning();

  /// Records a proposal (propose or iterate) without unlocking spawning.
  ///
  /// Requires PLAN (`plan`) and SPEC (`spec`) in addition to the core plan
  /// fields. Throws [OrchestratorPlanValidationException] when invalid.
  /// Repeated calls append a new revision (v2, v3, ...) preserving the
  /// iteration history; a new revision invalidates prior QA reviews.
  OrchestratorPlanProposal propose(
    OrchestratorPlan plan, {
    String author = OrchestratorPlan.defaultAuthor,
    String note = '',
  }) {
    final errors = validateForPlanning(plan);
    if (errors.isNotEmpty) {
      throw OrchestratorPlanValidationException(errors);
    }
    final trimmedAuthor = author.trim().isEmpty
        ? OrchestratorPlan.defaultAuthor
        : author.trim();
    final proposal = OrchestratorPlanProposal.fromPlan(
      plan,
      version: nextVersion,
      author: trimmedAuthor,
      note: note.trim(),
    );
    _proposals.add(proposal);
    _reviews.clear();
    _pending = plan.copyWith(
      version: proposal.version,
      status: OrchestratorPlanStatus.proposed,
      author: trimmedAuthor,
      proposals: List.of(_proposals),
    );
    return proposal;
  }

  /// Records a QA review for the current (pending or approved) plan.
  ///
  /// Throws [OrchestratorPlanValidationException] when no plan exists, the
  /// reviewer is empty, the score is outside `0..100`, or a failing review
  /// carries no issues.
  OrchestratorPlanReview addReview({
    required String reviewer,
    required int score,
    required OrchestratorReviewVerdict verdict,
    List<String> issues = const [],
    String note = '',
  }) {
    if (_pending == null && _plan == null) {
      throw const OrchestratorPlanValidationException([
        '没有待评审的 PLAN/SPEC 提案，请先调用 orchestrator_plan(action:"propose") 提交 PLAN 与 SPEC',
      ]);
    }
    final cleanReviewer = reviewer.trim();
    final cleanIssues = [
      for (final issue in issues)
        if (issue.trim().isNotEmpty) issue.trim(),
    ];
    final errors = <String>[
      if (cleanReviewer.isEmpty) 'reviewer 不能为空',
      if (score < 0 || score > 100) 'score 必须在 0..100 之间',
      if (verdict == OrchestratorReviewVerdict.fail && cleanIssues.isEmpty)
        'verdict=fail 时必须提供至少一条 issues',
    ];
    if (errors.isNotEmpty) {
      throw OrchestratorPlanValidationException(errors);
    }
    final review = OrchestratorPlanReview(
      version: nextReviewVersion,
      reviewer: cleanReviewer.isEmpty
          ? OrchestratorPlan.defaultAuthor
          : cleanReviewer,
      score: score,
      verdict: verdict,
      issues: cleanIssues,
      note: note.trim(),
    );
    _reviews.add(review);
    return review;
  }

  /// Restores a persisted QA review event (cold-start replay).
  void restoreReview(OrchestratorPlanReview review) {
    _reviews.add(review);
  }

  /// Combines all recorded proposals into one plan.
  ///
  /// The latest non-empty goal/acceptance/plan/spec wins, architectures are
  /// concatenated with `[vN author]` markers, and tasks are deduplicated by
  /// `title|role` with colliding ids renumbered.
  OrchestratorPlan? mergedPlan() {
    if (_proposals.isEmpty) return _pending;
    var goal = '';
    var acceptance = '';
    var plan = '';
    var spec = '';
    final architectures = <String>[];
    final tasks = <OrchestratorPlanTask>[];
    final usedIds = <String>{};
    final seenTaskKeys = <String>{};
    var author = _proposals.last.author;
    for (final p in _proposals) {
      if (p.goal.trim().isNotEmpty) goal = p.goal.trim();
      if (p.acceptance.trim().isNotEmpty) acceptance = p.acceptance.trim();
      if (p.plan.trim().isNotEmpty) plan = p.plan.trim();
      if (p.spec.trim().isNotEmpty) spec = p.spec.trim();
      if (p.architecture.trim().isNotEmpty) {
        architectures.add('[v${p.version} ${p.author}] ${p.architecture.trim()}');
      }
      for (final t in p.tasks) {
        final key =
            '${t.title.trim().toLowerCase()}|${t.role.trim().toLowerCase()}';
        if (!seenTaskKeys.add(key)) continue;
        var id = t.id.trim();
        if (id.isEmpty || !usedIds.add(id)) {
          var n = tasks.length + 1;
          while (usedIds.contains('T$n')) {
            n++;
          }
          id = 'T$n';
          usedIds.add(id);
        }
        tasks.add(t.copyWith(id: id));
      }
    }
    final validIds = {for (final t in tasks) t.id};
    final cleanedTasks = [
      for (final t in tasks)
        t.copyWith(
          dependsOn: [
            for (final dep in t.dependsOn)
              if (dep != t.id && validIds.contains(dep)) dep,
          ],
        ),
    ];
    if (tasks.isEmpty) return null;
    author = _proposals.isEmpty ? author : _proposals.last.author;
    return OrchestratorPlan(
      goal: goal,
      architecture: architectures.join('\n'),
      tasks: cleanedTasks,
      acceptance: acceptance,
      plan: plan,
      spec: spec,
      version: _proposals.length,
      status: OrchestratorPlanStatus.proposed,
      author: author,
      proposals: List.of(_proposals),
    );
  }

  /// Approves the pending plan (or the merged proposals when [merge] is true)
  /// and transitions to [OrchestratorPlanPhase.executing].
  ///
  /// Requires PLAN + SPEC and at least one passing QA review
  /// (`verdict == pass && score >= OrchestratorPlanReview.passThreshold`).
  /// Throws [OrchestratorPlanValidationException] otherwise.
  OrchestratorPlan approve({bool merge = false}) {
    final candidate = merge ? mergedPlan() : _pending;
    if (candidate == null || validate(candidate).isNotEmpty) {
      throw const OrchestratorPlanValidationException([
        '没有待批准的规划提案，请先调用 orchestrator_plan(action:"propose") 提交规划',
      ]);
    }
    if (!candidate.hasPlanAndSpec) {
      throw const OrchestratorPlanValidationException([
        '先完成 PLAN+SPEC + QA 质检：提案缺少 plan（PLAN）或 spec（SPEC）',
      ]);
    }
    if (!hasPassingReview) {
      throw OrchestratorPlanValidationException([
        '先完成 PLAN+SPEC + QA 质检：尚无通过的 QA 评审（需 verdict=pass 且 '
            'score≥${OrchestratorPlanReview.passThreshold}），请 QA 编排调用 '
            'orchestrator_plan(action:"review", score, verdict, issues) 评审后再 approve',
      ]);
    }
    _plan = candidate.copyWith(
      version: _proposals.isNotEmpty
          ? _proposals.length
          : candidate.version,
      status: OrchestratorPlanStatus.approved,
      proposals: List.of(_proposals),
    );
    _pending = null;
    return _plan!;
  }

  /// Accepts [plan] as an approved plan immediately (or throws when invalid).
  void accept(OrchestratorPlan plan) {
    final errors = validate(plan);
    if (errors.isNotEmpty) {
      throw OrchestratorPlanValidationException(errors);
    }
    if (_proposals.isEmpty && plan.proposals.isNotEmpty) {
      _proposals.addAll(plan.proposals);
    }
    if (_proposals.isEmpty) {
      _proposals.add(
        OrchestratorPlanProposal.fromPlan(
          plan,
          version: plan.version,
          author: plan.author,
        ),
      );
    }
    _pending = null;
    _plan = plan.copyWith(
      status: OrchestratorPlanStatus.approved,
      proposals: List.of(_proposals),
    );
  }

  /// Restores a persisted plan record:
  /// - `approved` plans restore as the accepted plan (returns `true`),
  /// - `proposed` plans restore as the pending proposal / iteration history
  ///   (returns `true`; phase stays `pendingApproval` / `planning`).
  bool restore(OrchestratorPlan plan) {
    switch (plan.status) {
      case OrchestratorPlanStatus.approved:
        final errors = validate(plan);
        if (errors.isNotEmpty) return false;
        _proposals.clear();
        _proposals.addAll(plan.proposals);
        if (_proposals.isEmpty) {
          _proposals.add(
            OrchestratorPlanProposal.fromPlan(
              plan,
              version: plan.version,
              author: plan.author,
            ),
          );
        }
        _pending = null;
        _plan = plan.copyWith(
          status: OrchestratorPlanStatus.approved,
          proposals: List.of(_proposals),
        );
        return true;
      case OrchestratorPlanStatus.proposed:
      case OrchestratorPlanStatus.draft:
        final errors = validate(plan);
        if (errors.isNotEmpty) return false;
        _proposals.clear();
        _proposals.addAll(plan.proposals);
        if (_proposals.isEmpty) {
          _proposals.add(
            OrchestratorPlanProposal.fromPlan(
              plan,
              version: plan.version,
              author: plan.author,
            ),
          );
        }
        _pending = plan.copyWith(
          status: OrchestratorPlanStatus.proposed,
          proposals: List.of(_proposals),
        );
        _plan = null;
        return true;
    }
  }

  /// Clears all plans, proposals, and QA reviews and returns to planning.
  void reset() {
    _plan = null;
    _pending = null;
    _proposals.clear();
    _reviews.clear();
  }
}
