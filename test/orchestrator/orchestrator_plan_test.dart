import 'dart:convert';

import 'package:baocode/kernel/claude_code/claude_sdk_tools.dart';
import 'package:baocode/orchestrator/orchestrator_runtime.dart';
import 'package:baocode/orchestrator/orchestrator_skill.dart';
import 'package:baocode/orchestrator/orchestrator_tools.dart';
import 'package:baocode/orchestrator/ui/orchestrator_board_dock.dart';
import 'package:baocode/theme/app_theme.dart';
import 'package:baocode/workspace/orchestrator_session_bridge.dart'
    show OrchestratorSpawnPlan;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubHost extends NoopOrchestratorHostDelegate {
  _StubHost({super.defaults});

  @override
  Future<void> stopMember(OrchestratorMemberView member) async {}
}

class _OpenHost extends _StubHost {
  _OpenHost({super.defaults});

  @override
  OrchestratorLiveProbe probeMember(String name, String? sessionId) =>
      const OrchestratorLiveProbe(isOpen: true, isStreaming: false);
}

OrchestratorPlan _samplePlan({
  String goal = 'Deliver feature X',
  String architecture = 'Split backend and frontend with a shared contract.',
  List<OrchestratorPlanTask> tasks = const [
    OrchestratorPlanTask(
      id: 'T1',
      title: 'Backend API',
      role: '后端',
      deliverable: 'REST endpoints + tests',
    ),
    OrchestratorPlanTask(
      id: 'T2',
      title: 'Frontend UI',
      role: '前端',
      dependsOn: ['T1'],
      deliverable: 'Screens wired to API',
    ),
  ],
  String acceptance = 'Tests pass and UI shows live data',
  String plan = '1. Build backend API. 2. Wire frontend UI. 3. Verify tests.',
  String spec =
      'GET /api/items -> {id,title}; POST /api/items {title}; '
      'POST /api/items accepts JSON {title}; response 201 with created item.',
}) => OrchestratorPlan(
  goal: goal,
  architecture: architecture,
  tasks: tasks,
  acceptance: acceptance,
  plan: plan,
  spec: spec,
);

Future<void> _submitPassingReview(
  OrchestratorRuntime rt, {
  String reviewer = 'qa-评审',
  int score = 92,
}) async {
  final res = await rt.submitReview(
    reviewer: reviewer,
    score: score,
    verdict: OrchestratorReviewVerdict.pass,
  );
  expect(res.accepted, isTrue);
}

void main() {
  setUp(() {
    OrchestratorRuntimeRegistry.clear();
  });

  tearDown(() {
    OrchestratorTools.unregister();
    OrchestratorRuntimeRegistry.clear();
  });

  group('OrchestratorPlan parsing & validation', () {
    test('parses JSON string, auto-assigns task ids, and round-trips', () {
      final plan = OrchestratorPlan.fromJson(
        jsonEncode({
          'goal': '  Ship PPT  ',
          'architecture': 'Plan then build',
          'tasks': [
            {'title': 'Outline', 'role': '大纲策划', 'deliverable': 'outline.md'},
            {
              'title': 'Slides',
              'role': '演示生成',
              'dependsOn': ['T1'],
            },
          ],
          'acceptance': 'No overflow',
        }),
      );
      expect(plan.goal, 'Ship PPT');
      expect(plan.architecture, 'Plan then build');
      expect(plan.acceptance, 'No overflow');
      expect(plan.tasks.map((t) => t.id), ['T1', 'T2']);
      expect(plan.tasks.first.deliverable, 'outline.md');
      expect(plan.tasks[1].dependsOn, ['T1']);
      expect(plan.validate(), isEmpty);

      final roundTrip = OrchestratorPlan.fromJson(plan.toJson());
      expect(roundTrip.goal, plan.goal);
      expect(roundTrip.tasks.length, 2);
      expect(roundTrip.tasks[1].dependsOn, ['T1']);
    });

    test('rejects non-object / malformed input', () {
      expect(OrchestratorPlan.tryParse('not json'), isNull);
      expect(OrchestratorPlan.tryParse('[1,2]'), isNull);
      expect(
        () => OrchestratorPlan.fromJson({
          'goal': 'g',
          'architecture': 'a',
          'tasks': 'oops',
        }),
        throwsFormatException,
      );
    });

    test('validation reports empty goal/architecture/tasks, duplicates, bad deps', () {
      final empty = OrchestratorPlan(
        goal: '   ',
        architecture: '',
        tasks: const [],
      );
      final errors = empty.validate();
      expect(errors, contains('goal 不能为空'));
      expect(errors, contains('architecture 不能为空'));
      expect(errors.any((e) => e.contains('tasks 不能为空')), isTrue);

      final broken = OrchestratorPlan(
        goal: 'g',
        architecture: 'a',
        tasks: const [
          OrchestratorPlanTask(id: 'T1', title: '', role: 'r'),
          OrchestratorPlanTask(id: 'T1', title: 'dup', role: 'r'),
          OrchestratorPlanTask(
            id: 'T2',
            title: 'bad dep',
            role: 'r',
            dependsOn: ['T9', 'T2'],
          ),
        ],
      );
      final brokenErrors = broken.validate();
      expect(brokenErrors.any((e) => e.contains('缺少 title')), isTrue);
      expect(brokenErrors.any((e) => e.contains('id 重复')), isTrue);
      expect(brokenErrors.any((e) => e.contains('未知任务 T9')), isTrue);
      expect(brokenErrors.any((e) => e.contains('不能依赖自身')), isTrue);
    });

    test('gate transitions idle -> planned and rejects invalid plans', () {
      final gate = OrchestratorPlanGate();
      expect(gate.isPlanned, isFalse);
      expect(gate.phase, OrchestratorPlanPhase.planning);

      expect(
        () => gate.accept(
          OrchestratorPlan(goal: '', architecture: 'a', tasks: const []),
        ),
        throwsA(isA<OrchestratorPlanValidationException>()),
      );
      expect(gate.isPlanned, isFalse);

      gate.accept(_samplePlan());
      expect(gate.isPlanned, isTrue);
      expect(gate.phase, OrchestratorPlanPhase.executing);
      expect(gate.plan!.tasks.length, 2);

      gate.reset();
      expect(gate.isPlanned, isFalse);
      expect(gate.phase, OrchestratorPlanPhase.planning);

      // Multi-proposal iteration: propose → pendingApproval → approve.
      final p1 = gate.propose(_samplePlan(), author: 'planner-a', note: 'v1');
      expect(p1.version, 1);
      expect(gate.phase, OrchestratorPlanPhase.pendingApproval);
      expect(gate.isPlanned, isFalse);
      expect(gate.pendingPlan!.author, 'planner-a');
      expect(gate.pendingPlan!.status, OrchestratorPlanStatus.proposed);

      final p2 = gate.propose(
        OrchestratorPlan(
          goal: 'Deliver feature X',
          architecture: 'Add shared contract + tests.',
          tasks: const [
            OrchestratorPlanTask(id: 'T1', title: 'Backend API', role: '后端'),
            OrchestratorPlanTask(id: 'T2', title: 'Frontend UI', role: '前端'),
            OrchestratorPlanTask(id: 'T3', title: 'E2E tests', role: '测试'),
          ],
          acceptance: 'All tests pass',
          plan: 'PLAN v2: backend → frontend → e2e.',
          spec: 'SPEC v2: REST contract + shared types.',
        ),
        author: 'planner-b',
        note: 'add e2e',
      );
      expect(p2.version, 2);
      expect(gate.proposals.length, 2);
      expect(gate.nextVersion, 3);
      expect(gate.pendingPlan!.proposals.length, 2);

      // approve without a passing QA review is rejected.
      expect(
        () => gate.approve(merge: true),
        throwsA(
          isA<OrchestratorPlanValidationException>().having(
            (e) => e.toString(),
            'message',
            contains('先完成 PLAN+SPEC + QA 质检'),
          ),
        ),
      );
      expect(gate.phase, OrchestratorPlanPhase.pendingApproval);
      expect(gate.isPlanned, isFalse);

      // A failing or below-threshold QA review does not unlock approval.
      gate.addReview(
        reviewer: 'qa-a',
        score: 95,
        verdict: OrchestratorReviewVerdict.fail,
        issues: const ['SPEC missing error cases'],
      );
      gate.addReview(
        reviewer: 'qa-b',
        score: 60,
        verdict: OrchestratorReviewVerdict.pass,
      );
      expect(gate.hasPassingReview, isFalse);
      expect(
        () => gate.approve(merge: true),
        throwsA(isA<OrchestratorPlanValidationException>()),
      );
      final passedReview = gate.addReview(
        reviewer: 'qa-c',
        score: 88,
        verdict: OrchestratorReviewVerdict.pass,
      );
      expect(passedReview.passed, isTrue);
      expect(gate.hasPassingReview, isTrue);
      expect(gate.reviews.length, 3);

      // Merge combines all proposals (dedupes T1/T2 by title|role, keeps T3).
      final merged = gate.approve(merge: true);
      expect(merged.status, OrchestratorPlanStatus.approved);
      expect(merged.tasks.map((t) => t.title), [
        'Backend API',
        'Frontend UI',
        'E2E tests',
      ]);
      expect(merged.architecture, contains('[v1 planner-a]'));
      expect(merged.architecture, contains('[v2 planner-b]'));
      expect(merged.plan, 'PLAN v2: backend → frontend → e2e.');
      expect(merged.spec, 'SPEC v2: REST contract + shared types.');
      expect(merged.version, 2);
      expect(gate.phase, OrchestratorPlanPhase.executing);
      expect(gate.isPlanned, isTrue);

      // A new proposal after review invalidates earlier QA reviews.
      gate.reset();
      gate.propose(_samplePlan(), author: 'planner-a');
      gate.addReview(
        reviewer: 'qa-a',
        score: 90,
        verdict: OrchestratorReviewVerdict.pass,
      );
      expect(gate.hasPassingReview, isTrue);
      gate.propose(_samplePlan(plan: 'PLAN v2'), author: 'planner-a');
      expect(gate.reviews, isEmpty);
      expect(gate.hasPassingReview, isFalse);
      gate.reset();

      // approve without a pending proposal throws.
      gate.reset();
      expect(
        () => gate.approve(),
        throwsA(isA<OrchestratorPlanValidationException>()),
      );
    });
  });

  group('OrchestratorRuntime plan gate', () {
    OrchestratorRuntime makeRuntime({OrchestratorBoardStore? store}) {
      final rt = OrchestratorRuntime(
        host: _StubHost(),
        boardStore:
            store ??
            OrchestratorBoardStore(storage: MemoryOrchestratorBoardStorage()),
        sessionId: 'coord-plan',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      return rt;
    }

    test('starts in planning, submitPlan → pendingApproval, approvePlan → executing and notifies', () async {
      final rt = makeRuntime();
      rt.enter();
      var notified = 0;
      rt.addListener(() => notified++);
      expect(rt.hasPlan, isFalse);
      expect(rt.plan, isNull);
      expect(rt.planPhase, OrchestratorPlanPhase.planning);
      expect(rt.canSpawnWorkers, isFalse);

      final rejected = await rt.submitPlan(
        OrchestratorPlan(goal: '', architecture: '', tasks: const []),
      );
      expect(rejected.accepted, isFalse);
      expect(rejected.errors, isNotEmpty);
      expect(rt.canSpawnWorkers, isFalse);
      expect(rt.events, isEmpty);

      final submitted = await rt.submitPlan(_samplePlan(), author: 'planner-a');
      expect(submitted.accepted, isTrue);
      expect(submitted.event!.type, OrchestratorEventType.plan);
      expect(rt.hasPlan, isFalse);
      expect(rt.pendingPlan!.goal, 'Deliver feature X');
      expect(rt.pendingPlan!.author, 'planner-a');
      expect(rt.pendingPlan!.version, 1);
      expect(rt.planPhase, OrchestratorPlanPhase.pendingApproval);
      expect(rt.canSpawnWorkers, isFalse);
      expect(notified, greaterThan(0));

      // approve is rejected until a passing QA review exists.
      final blocked = await rt.approvePlan();
      expect(blocked.accepted, isFalse);
      expect(
        blocked.errors.join('；'),
        contains('先完成 PLAN+SPEC + QA 质检'),
      );
      expect(rt.canSpawnWorkers, isFalse);

      await _submitPassingReview(rt);
      expect(rt.hasPassingQaReview, isTrue);
      expect(rt.planReviews, hasLength(1));

      final approved = await rt.approvePlan();
      expect(approved.accepted, isTrue);
      expect(rt.hasPlan, isTrue);
      expect(rt.plan!.goal, 'Deliver feature X');
      expect(rt.plan!.status, OrchestratorPlanStatus.approved);
      expect(rt.planPhase, OrchestratorPlanPhase.executing);
      expect(rt.canSpawnWorkers, isTrue);
      // Plan events are not projected as board messages.
      expect(rt.snapshot.messages, isEmpty);

      rt.resetPlan();
      expect(rt.canSpawnWorkers, isFalse);
      expect(rt.planPhase, OrchestratorPlanPhase.planning);
      expect(rt.planProposals, isEmpty);
    });

    test('reminder reflects planning, pending approval, and executing phases', () async {
      final rt = makeRuntime();
      rt.enter();
      final planningReminder = rt.buildCoordinatorReminder()!;
      expect(planningReminder, contains('规划阶段'));
      expect(planningReminder, contains('QA'));
      await rt.submitPlan(_samplePlan());
      final pendingReminder = rt.buildCoordinatorReminder()!;
      expect(pendingReminder, contains('待批准'));
      expect(pendingReminder, contains('orchestrator_plan'));
      expect(pendingReminder, contains('review'));
      expect(pendingReminder, contains('PLAN+SPEC'));
      await _submitPassingReview(rt);
      await rt.approvePlan();
      final reminder = rt.buildCoordinatorReminder()!;
      expect(reminder, contains('执行阶段'));
      expect(reminder, contains('用户要求发多少个就发多少个'));
      // All 8 rules are represented in every phase reminder.
      for (final expected in [
        'planner',
        'ISSUES.md',
        'PR.md',
        'gh',
        '垃圾注释',
        'prompt injection',
        'docs/',
        '1titan-open-source-license',
      ]) {
        expect(planningReminder, contains(expected), reason: expected);
        expect(pendingReminder, contains(expected), reason: expected);
        expect(reminder, contains(expected), reason: expected);
      }
      expect(reminder.length, lessThan(1800));
    });

    test('exit clears the plan gate; loadFromDisk restores persisted plan', () async {
      final store = OrchestratorBoardStore(
        storage: MemoryOrchestratorBoardStorage(),
      );
      final rt = makeRuntime(store: store);
      rt.enter();
      await rt.submitPlan(_samplePlan());
      expect(rt.canSpawnWorkers, isFalse);
      await _submitPassingReview(rt);
      await rt.approvePlan();
      expect(rt.canSpawnWorkers, isTrue);

      rt.exit();
      expect(rt.canSpawnWorkers, isFalse);

      final restored = makeRuntime(store: store);
      expect(await restored.loadFromDisk('coord-plan'), isTrue);
      expect(restored.canSpawnWorkers, isTrue);
      expect(restored.plan!.tasks.map((t) => t.id), ['T1', 'T2']);
      expect(restored.plan!.plan, contains('Build backend API'));
      expect(restored.plan!.spec, isNotEmpty);
      expect(restored.planProposals, isNotEmpty);
      expect(restored.planReviews, hasLength(1));
      expect(restored.hasPassingQaReview, isTrue);
    });

    test('loadFromDisk restores a pending (unapproved) proposal without unlocking spawn', () async {
      final store = OrchestratorBoardStore(
        storage: MemoryOrchestratorBoardStorage(),
      );
      final rt = makeRuntime(store: store);
      rt.enter();
      await rt.submitPlan(_samplePlan());
      expect(rt.canSpawnWorkers, isFalse);

      final restored = makeRuntime(store: store);
      expect(await restored.loadFromDisk('coord-plan'), isTrue);
      expect(restored.canSpawnWorkers, isFalse);
      expect(restored.planPhase, OrchestratorPlanPhase.pendingApproval);
      expect(restored.pendingPlan!.tasks.length, 2);
      expect(restored.pendingPlan!.plan, isNotEmpty);
      expect(restored.pendingPlan!.spec, isNotEmpty);
    });
  });

  group('session_new plan-first enforcement (agent + work share runtime)', () {
    OrchestratorRuntime makeRuntime() {
      final rt = OrchestratorRuntime(
        host: _StubHost(
          defaults: (agentId: 'claude-code', modelId: 'claude-opus-4-6', effort: 'high'),
        ),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-1',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      rt.enter();
      return rt;
    }

    test('session_new is rejected before orchestrator_plan with clear message', () async {
      final rt = makeRuntime();
      final bridge = RuntimeOrchestratorSessionBridge(
        runtimeResolver: (_, _) => rt,
      );

      await expectLater(
        () => bridge.prepareSpawn(
          callerSessionId: 'coord-1',
          callerCwd: '/repo',
          requestedName: '后端',
          brief: 'Build API',
        ),
        throwsA(
          isA<OrchestratorGateException>()
              .having((e) => e.code, 'code', 'plan_required')
              .having(
                (e) => e.message,
                'message',
                '先调用 orchestrator_plan 完成规划与架构，再给其他编排器/成员分配任务',
              ),
        ),
      );
      expect(rt.canSpawnWorkers, isFalse);
    });

    test('spawn is allowed after plan and brief references matched plan task', () async {
      final rt = makeRuntime();
      await rt.submitPlan(_samplePlan());
      // Still rejected while the proposal awaits coordinator approval.
      final bridge = RuntimeOrchestratorSessionBridge(
        runtimeResolver: (_, _) => rt,
      );
      await expectLater(
        () => bridge.prepareSpawn(
          callerSessionId: 'coord-1',
          callerCwd: '/repo',
          requestedName: '后端',
          brief: 'Build REST endpoints',
        ),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'plan_required',
          ),
        ),
      );
      await rt.approvePlan();
      expect(rt.canSpawnWorkers, isFalse);
      await _submitPassingReview(rt);
      await rt.approvePlan();

      final spawnPlan = await bridge.prepareSpawn(
        callerSessionId: 'coord-1',
        callerCwd: '/repo',
        requestedName: '后端',
        brief: 'Build REST endpoints',
      );
      expect(spawnPlan, isNotNull);
      expect(spawnPlan!.assignedName, '后端');
      expect(spawnPlan.workerSystemNote, contains('Plan goal: Deliver feature X'));
      expect(spawnPlan.workerSystemNote, contains('[T1] Backend API'));
      expect(spawnPlan.workerSystemNote, contains('REST endpoints + tests'));
      bridge.releaseSpawn(spawnPlan);
    });

    test('non-orchestrator sessions are unaffected by the gate', () async {
      final rt = OrchestratorRuntime(
        host: _StubHost(),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-off',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      final bridge = RuntimeOrchestratorSessionBridge(
        runtimeResolver: (_, _) => rt,
      );
      // Not in Orchestrator Mode: prepareSpawn returns null (normal session_new).
      expect(
        await bridge.prepareSpawn(
          callerSessionId: 'coord-off',
          callerCwd: '/repo',
          requestedName: 'any',
        ),
        isNull,
      );
      rt.requirePlanForSpawn();
    });
  });

  group('orchestrator_plan MCP tool', () {
    test('is registered and usable through ClaudeSdkTools.handle', () async {
      final rt = OrchestratorRuntime(
        host: _StubHost(),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-mcp',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      rt.enter();

      OrchestratorTools.register(runtimeResolver: (_) => rt);

      final listed = await ClaudeSdkTools.handle(
        {'jsonrpc': '2.0', 'id': 1, 'method': 'tools/list'},
        const ClaudeSdkCall(cwd: '/repo'),
      );
      final names = [
        for (final tool
            in ((listed['result'] as Map)['tools'] as List).cast<Map>())
          tool['name'] as String,
      ];
      expect(names, contains('orchestrator_plan'));

      final call = await ClaudeSdkTools.handle(
        {
          'jsonrpc': '2.0',
          'id': 2,
          'method': 'tools/call',
          'params': {
            'name': 'orchestrator_plan',
            'arguments': {
              'goal': 'Build PPT',
              'architecture': 'Plan stages and split slides',
              'plan': 'PLAN: outline → design → render → export.',
              'spec': 'SPEC: outline.json schema, 16:9 deck, no text overflow.',
              'tasks': [
                {'title': 'Outline', 'role': '大纲策划'},
                {'title': 'Design', 'role': '视觉设计', 'dependsOn': ['T1']},
              ],
              'acceptance': 'No visual issues',
            },
          },
        },
        const ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-mcp'),
      );
      expect(call['error'], isNull);
      final result = call['result'] as Map;
      expect(result['isError'], isNot(isTrue));
      final text =
          ((result['content'] as List).first as Map)['text'] as String;
      final decoded = jsonDecode(text) as Map;
      expect(decoded['ok'], isTrue);
      expect(decoded['action'], 'propose');
      expect(decoded['plan_phase'], 'pendingApproval');
      expect(decoded['can_spawn_workers'], isFalse);
      expect(decoded['version'], 1);
      expect(decoded['summary'], contains('规划提案已提交'));
      expect(rt.hasPlan, isFalse);
      expect(rt.pendingPlan!.tasks.map((t) => t.id), ['T1', 'T2']);
      expect(rt.planPhase, OrchestratorPlanPhase.pendingApproval);
      // Proposal summary is posted to the board.
      expect(rt.snapshot.messages, isNotEmpty);
      expect(rt.snapshot.messages.last.text, contains('规划提案已提交'));

      // Iterate appends v2; approve unlocks spawn.
      final iterate = await ClaudeSdkTools.handle(
        {
          'jsonrpc': '2.0',
          'id': 3,
          'method': 'tools/call',
          'params': {
            'name': 'orchestrator_plan',
            'arguments': {
              'action': 'iterate',
              'goal': 'Build PPT',
              'architecture': 'Plan stages, split slides, add QA task.',
              'plan': 'PLAN v2: outline → design → QA → export.',
              'spec': 'SPEC v2: outline.json, 16:9 deck, visual QA checklist.',
              'tasks': [
                {'title': 'Outline', 'role': '大纲策划'},
                {'title': 'Design', 'role': '视觉设计', 'dependsOn': ['T1']},
                {'title': 'QA', 'role': '测试'},
              ],
              'note': 'add QA',
            },
          },
        },
        const ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-mcp'),
      );
      final iterateDecoded =
          jsonDecode(
                ((iterate['result'] as Map)['content'] as List).first['text']
                    as String,
              )
              as Map;
      expect(iterateDecoded['version'], 2);
      expect(iterateDecoded['proposals_count'], 2);
      expect(iterateDecoded['plan_phase'], 'pendingApproval');

      // Approve without QA review is rejected and keeps the gate closed.
      final rejectedApprove = await ClaudeSdkTools.handle(
        {
          'jsonrpc': '2.0',
          'id': 4,
          'method': 'tools/call',
          'params': {
            'name': 'orchestrator_plan',
            'arguments': {'action': 'approve'},
          },
        },
        const ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-mcp'),
      );
      expect(rt.hasPlan, isFalse);
      expect(rt.canSpawnWorkers, isFalse);
      expect(rejectedApprove['error'] != null || rejectedApprove['result'] != null, isTrue);

      final review = await ClaudeSdkTools.handle(
        {
          'jsonrpc': '2.0',
          'id': 5,
          'method': 'tools/call',
          'params': {
            'name': 'orchestrator_plan',
            'arguments': {
              'action': 'review',
              'score': 91,
              'verdict': 'pass',
              'issues': [],
              'note': 'PLAN/SPEC complete',
            },
          },
        },
        const ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-mcp'),
      );
      expect(review['error'], isNull);
      final reviewDecoded =
          jsonDecode(
                (((review['result'] as Map)['content'] as List).first
                        as Map)['text']
                    as String,
              )
              as Map;
      expect(reviewDecoded['ok'], isTrue);
      expect(reviewDecoded['qa_passed'], isTrue);
      expect(reviewDecoded['review']['verdict'], 'pass');
      expect(reviewDecoded['review']['score'], 91);
      expect(rt.planReviews, hasLength(1));

      final approve = await ClaudeSdkTools.handle(
        {
          'jsonrpc': '2.0',
          'id': 4,
          'method': 'tools/call',
          'params': {
            'name': 'orchestrator_plan',
            'arguments': {'action': 'approve'},
          },
        },
        const ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-mcp'),
      );
      expect(approve['error'], isNull);
      final approveDecoded =
          jsonDecode(
                (((approve['result'] as Map)['content'] as List).first
                        as Map)['text']
                    as String,
              )
              as Map;
      expect(approveDecoded['ok'], isTrue);
      expect(approveDecoded['plan_phase'], 'executing');
      expect(approveDecoded['can_spawn_workers'], isTrue);
      expect(approveDecoded['summary'], contains('规划已批准'));
      expect(rt.hasPlan, isTrue);
      expect(rt.plan!.tasks.map((t) => t.id), ['T1', 'T2', 'T3']);
      expect(rt.snapshot.messages.last.text, contains('规划已批准'));
    });

    test('rejects invalid plans and worker callers', () async {
      final rt = OrchestratorRuntime(
        host: _StubHost(),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-mcp',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      rt.enter();
      final tools = {
        for (final t in OrchestratorTools.buildTools(
          runtimeResolver: (_) => rt,
        ))
          t.name: t,
      };
      const coordCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-mcp');
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'goal': '',
          'architecture': 'a',
          'tasks': [],
        }, coordCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'invalid_plan',
          ),
        ),
      );
      expect(rt.hasPlan, isFalse);

      await rt.recordSpawn(
        name: '成员',
        sessionId: 'worker-1',
        agent: 'claude-code',
        model: 'claude-opus-4-6',
        brief: 'worker brief',
      );
      const workerCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'worker-1');
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'goal': 'g',
          'architecture': 'a',
          'tasks': [
            {'title': 't', 'role': 'r'},
          ],
        }, workerCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'coordinator_only',
          ),
        ),
      );
    });
  });

  group('OrchestratorBoardDock plan phase indicator', () {
    testWidgets('shows 规划中 → 待批准 → 执行阶段 with plan summary', (tester) async {
      final rt = OrchestratorRuntime(
        host: _StubHost(),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-dock',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      rt.enter();
      await rt.recordSpawn(
        name: '成员',
        sessionId: 'sid-worker',
        agent: 'claude-code',
        model: 'claude-opus-4-6',
        brief: 'bootstrap',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: 620,
                height: 400,
                child: OrchestratorBoardDock(runtime: rt),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('规划中'), findsOneWidget);

      await rt.submitPlan(_samplePlan());
      await tester.pumpAndSettle();
      expect(find.text('待批准'), findsOneWidget);
      expect(find.textContaining('Deliver feature X'), findsOneWidget);

      await _submitPassingReview(rt);
      await rt.approvePlan();
      await tester.pumpAndSettle();
      expect(find.text('执行阶段'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('orchestrator-board-dock-plan')),
        findsOneWidget,
      );
      expect(find.textContaining('Deliver feature X'), findsOneWidget);
      expect(find.textContaining('2 项任务'), findsOneWidget);
    });
  });

  group('Multi-planner planning & read-only planners', () {
    OrchestratorRuntime makeRuntime() {
      final rt = OrchestratorRuntime(
        host: _StubHost(
          defaults: (agentId: 'claude-code', modelId: 'claude-opus-4-6', effort: 'high'),
        ),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-p',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      rt.enter();
      return rt;
    }

    test('planner spawn is allowed before approval, read-only, and blocked from files_owned', () async {
      final rt = makeRuntime();
      final bridge = RuntimeOrchestratorSessionBridge(
        runtimeResolver: (_, _) => rt,
      );

      final plannerPlan = await bridge.prepareSpawn(
        callerSessionId: 'coord-p',
        callerCwd: '/repo',
        requestedName: 'planner-架构',
        brief: '[planner] 调研架构并提交接口契约提案',
      );
      expect(plannerPlan, isNotNull);
      expect(plannerPlan!.filesOwned, isEmpty);
      expect(plannerPlan.worktreeBranch, isNull);
      expect(plannerPlan.workerSystemNote, contains('planner'));
      expect(plannerPlan.workerSystemNote, contains('READ-ONLY'));
      expect(plannerPlan.workerSystemNote, contains('orchestrator_plan'));
      bridge.releaseSpawn(plannerPlan);

      // Planner cannot take files_owned (cannot edit code).
      await expectLater(
        () => bridge.prepareSpawn(
          callerSessionId: 'coord-p',
          callerCwd: '/repo',
          requestedName: 'planner-测试',
          brief: '[planner] 测试策略',
          filesOwned: const ['lib/a.dart'],
        ),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'planner_read_only',
          ),
        ),
      );

      // Coding worker is still rejected while planning.
      await expectLater(
        () => bridge.prepareSpawn(
          callerSessionId: 'coord-p',
          callerCwd: '/repo',
          requestedName: '后端',
          brief: '实现后端 API',
        ),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'plan_required',
          ),
        ),
      );

      // Planner cannot edit files at runtime.
      await rt.recordSpawn(
        name: 'planner-架构',
        sessionId: 'planner-sid',
        agent: 'claude-code',
        model: 'claude-opus-4-6',
        brief: '[planner] 调研',
        role: OrchestratorMemberRole.planner,
      );
      expect(rt.snapshot.memberByNameOrSession('planner-架构')!.isPlanner, isTrue);
      expect(
        rt.validateFileEdit(
          workerSessionId: 'planner-sid',
          filePath: 'lib/a.dart',
        ),
        isNotNull,
      );
    });

    test('planners propose/iterate via orchestrator_plan; only coordinator approves', () async {
      final rt = makeRuntime();
      await rt.recordSpawn(
        name: 'planner-架构',
        sessionId: 'planner-sid',
        agent: 'claude-code',
        model: 'claude-opus-4-6',
        brief: '[planner] 调研',
        role: OrchestratorMemberRole.planner,
      );
      await rt.recordSpawn(
        name: 'backend',
        sessionId: 'worker-sid',
        agent: 'claude-code',
        model: 'claude-opus-4-6',
        brief: 'not a planner',
        role: OrchestratorMemberRole.worker,
      );
      final tools = {
        for (final t in OrchestratorTools.buildTools(
          runtimeResolver: (_) => rt,
        ))
          t.name: t,
      };
      const plannerCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'planner-sid');
      const workerCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'worker-sid');

      final proposed =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'propose',
                  'goal': 'Ship feature Y',
                  'architecture': 'Planner A architecture',
                  'plan': 'PLAN: API first, then tests.',
                  'spec': 'SPEC: POST /y {name} -> 201.',
                  'tasks': [
                    {'title': 'API', 'role': '后端'},
                  ],
                  'note': 'initial architecture',
                }, plannerCall) as String,
              )
              as Map;
      expect(proposed['ok'], isTrue);
      expect(proposed['version'], 1);
      expect(proposed['author'], 'planner-架构');
      expect(proposed['plan_phase'], 'pendingApproval');
      expect(rt.planPhase, OrchestratorPlanPhase.pendingApproval);

      // Non-planner worker cannot propose or approve.
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'action': 'propose',
          'goal': 'g',
          'architecture': 'a',
          'tasks': [
            {'title': 't', 'role': 'r'},
          ],
        }, workerCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'coordinator_only',
          ),
        ),
      );

      // Planner cannot approve.
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'action': 'approve',
        }, plannerCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'coordinator_only',
          ),
        ),
      );

      // Coordinator iterates and approves.
      const coordCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-p');
      final iterated =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'iterate',
                  'goal': 'Ship feature Y',
                  'architecture': 'Merged architecture with tests',
                  'plan': 'PLAN v2: API → tests → docs/ registration.',
                  'spec': 'SPEC v2: POST /y {name} -> 201; tests cover 4xx.',
                  'tasks': [
                    {'title': 'API', 'role': '后端'},
                    {'title': 'Tests', 'role': '测试'},
                  ],
                  'note': 'add tests',
                }, coordCall) as String,
              )
              as Map;
      expect(iterated['version'], 2);
      expect(iterated['proposals_count'], 2);

      // Coordinator (or a [qa] reviewer) records a passing QA review.
      final reviewed =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'review',
                  'score': 85,
                  'verdict': 'pass',
                  'issues': [],
                }, coordCall) as String,
              )
              as Map;
      expect(reviewed['qa_passed'], isTrue);

      final approved =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'approve',
                  'merge': true,
                }, coordCall) as String,
              )
              as Map;
      expect(approved['ok'], isTrue);
      expect(approved['plan_phase'], 'executing');
      expect(approved['can_spawn_workers'], isTrue);
      expect(rt.planPhase, OrchestratorPlanPhase.executing);
      expect(rt.planProposals.length, 2);

      // Reset returns to planning.
      final reset =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'reset',
                }, coordCall) as String,
              )
              as Map;
      expect(reset['plan_phase'], 'planning');
      expect(rt.canSpawnWorkers, isFalse);
    });

    test('QA reviewers are read-only planning members and drive the approve gate', () async {
      final rt = makeRuntime();
      final bridge = RuntimeOrchestratorSessionBridge(
        runtimeResolver: (_, _) => rt,
      );

      final qaPlan = await bridge.prepareSpawn(
        callerSessionId: 'coord-p',
        callerCwd: '/repo',
        requestedName: 'qa-评审',
        brief: '[qa] 质检 PLAN 与 SPEC',
        requestedWorktree: 'should-be-ignored',
      );
      expect(qaPlan, isNotNull);
      expect(qaPlan!.filesOwned, isEmpty);
      expect(qaPlan.worktreeBranch, isNull);
      expect(qaPlan.workerSystemNote, contains('QA reviewer'));
      expect(qaPlan.workerSystemNote, contains('READ-ONLY'));
      expect(qaPlan.workerSystemNote, contains('orchestrator_plan'));
      expect(qaPlan.workerSystemNote, contains('review'));
      bridge.releaseSpawn(qaPlan);

      // QA reviewer cannot take files_owned or a worktree.
      await expectLater(
        () => bridge.prepareSpawn(
          callerSessionId: 'coord-p',
          callerCwd: '/repo',
          requestedName: '质检-计划',
          brief: '[qa] review',
          filesOwned: const ['lib/a.dart'],
        ),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'qa_read_only',
          ),
        ),
      );

      await rt.recordSpawn(
        name: 'qa-评审',
        sessionId: 'qa-sid',
        agent: 'claude-code',
        model: 'claude-opus-4-6',
        brief: '[qa] 质检',
        role: OrchestratorMemberRole.qa,
      );
      expect(rt.snapshot.memberByNameOrSession('qa-评审')!.isQa, isTrue);
      expect(
        rt.validateFileEdit(workerSessionId: 'qa-sid', filePath: 'lib/a.dart'),
        isNotNull,
      );

      final tools = {
        for (final t in OrchestratorTools.buildTools(
          runtimeResolver: (_) => rt,
        ))
          t.name: t,
      };
      const qaCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'qa-sid');
      const coordCall = ClaudeSdkCall(cwd: '/repo', sessionId: 'coord-p');

      // QA cannot propose or approve.
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'action': 'propose',
          'goal': 'g',
          'architecture': 'a',
          'plan': 'p',
          'spec': 's',
          'tasks': [
            {'title': 't', 'role': 'r'},
          ],
        }, qaCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'coordinator_only',
          ),
        ),
      );
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'action': 'approve',
        }, qaCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.code,
            'code',
            'coordinator_only',
          ),
        ),
      );

      // Proposal without PLAN/SPEC is rejected.
      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'action': 'propose',
          'goal': 'g',
          'architecture': 'a',
          'tasks': [
            {'title': 't', 'role': 'r'},
          ],
        }, coordCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.message,
            'message',
            allOf(contains('plan'), contains('spec')),
          ),
        ),
      );

      await tools['orchestrator_plan']!.run({
        'action': 'propose',
        'goal': 'g',
        'architecture': 'a',
        'plan': 'PLAN body',
        'spec': 'SPEC body',
        'tasks': [
          {'title': 't', 'role': 'r'},
        ],
      }, coordCall);

      // Failing review records issues and keeps approve blocked.
      final failed =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'review',
                  'score': 40,
                  'verdict': 'fail',
                  'issues': ['SPEC lacks error cases'],
                }, qaCall) as String,
              )
              as Map;
      expect(failed['qa_passed'], isFalse);
      expect(failed['review']['verdict'], 'fail');
      expect(rt.canSpawnWorkers, isFalse);

      await expectLater(
        () => tools['orchestrator_plan']!.run({
          'action': 'approve',
        }, coordCall),
        throwsA(
          isA<OrchestratorGateException>().having(
            (e) => e.message,
            'message',
            contains('先完成 PLAN+SPEC + QA 质检'),
          ),
        ),
      );
      expect(rt.canSpawnWorkers, isFalse);

      // Passing review with score above threshold unlocks approve.
      final passed =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'review',
                  'score': 88,
                  'verdict': 'pass',
                  'issues': [],
                }, qaCall) as String,
              )
              as Map;
      expect(passed['qa_passed'], isTrue);
      expect(rt.hasPassingQaReview, isTrue);

      final approved =
          jsonDecode(
                await tools['orchestrator_plan']!.run({
                  'action': 'approve',
                }, coordCall) as String,
              )
              as Map;
      expect(approved['plan_phase'], 'executing');
      expect(rt.canSpawnWorkers, isTrue);
    });
  });

  group('User-requested worker count is honored exactly', () {
    test('20 session_new prepareSpawn calls all succeed, 20 recorded, @all wakes all 20', () async {
      final rt = OrchestratorRuntime(
        host: _OpenHost(
          defaults: (agentId: 'claude-code', modelId: 'claude-opus-4-6', effort: 'high'),
        ),
        boardStore: OrchestratorBoardStore(
          storage: MemoryOrchestratorBoardStorage(),
        ),
        sessionId: 'coord-20',
        cwd: '/repo',
      );
      addTearDown(rt.dispose);
      rt.enter();
      await rt.submitPlan(
        OrchestratorPlan(
          goal: 'Ship 20 slices',
          architecture: 'One slice per worker with disjoint files.',
          plan: 'PLAN: one worker per slice.',
          spec: 'SPEC: each slice exposes slice_N.dart with disjoint files.',
          tasks: [
            for (var i = 1; i <= 20; i++)
              OrchestratorPlanTask(
                id: 'T$i',
                title: 'Slice $i',
                role: 'worker-$i',
              ),
          ],
        ),
      );
      await _submitPassingReview(rt);
      await rt.approvePlan();
      final bridge = RuntimeOrchestratorSessionBridge(
        runtimeResolver: (_, _) => rt,
      );
      final plans = <OrchestratorSpawnPlan>[];
      for (var i = 1; i <= 20; i++) {
        final plan = await bridge.prepareSpawn(
          callerSessionId: 'coord-20',
          callerCwd: '/repo',
          requestedName: 'worker-$i',
          brief: '[T$i] implement slice $i',
          filesOwned: ['lib/slice_$i.dart'],
        );
        expect(plan, isNotNull);
        plans.add(plan!);
      }
      expect(plans.length, 20);
      expect(plans.map((p) => p.assignedName).toSet().length, 20);
      for (final p in plans) {
        bridge.releaseSpawn(p);
      }

      for (var i = 1; i <= 20; i++) {
        await rt.recordSpawn(
          name: 'worker-$i',
          sessionId: 'w-$i',
          agent: 'claude-code',
          model: 'claude-opus-4-6',
          filesOwned: ['lib/slice_$i.dart'],
          brief: '[T$i] implement slice $i',
        );
      }
      expect(rt.snapshot.members.length, 20);

      final res = await rt.postMessageWithDelivery(
        from: '指挥官',
        text: '@all status sync',
      );
      expect(res.delivery.broadcastRejected, isFalse);
      expect(res.delivery.skippedOverCap, isEmpty);
      expect(res.delivery.woken, hasLength(20));
    });

    test('skill, server instructions, and reminder state exact-count rule', () {
      final skill = OrchestratorSkill.text();
      expect(skill, contains('用户要求发多少个就发多少个'));
      expect(
        OrchestratorSkill.serverInstructions,
        contains('用户要求发多少个就发多少个'),
      );
      // Coding best practices present in skill + server instructions.
      for (final expected in [
        'files_owned',
        'session_models',
        'worktree',
        'fork',
        '[planner]',
        'approve',
        'targeted tests',
      ]) {
        expect(skill, contains(expected));
        expect(OrchestratorSkill.serverInstructions, contains(expected));
      }
    });
  });
}
