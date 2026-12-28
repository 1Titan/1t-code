import 'package:one_t_code/src/i18n/gui_messages.dart';
import 'package:one_t_code/src/i18n/i18n.dart';
import 'package:test/test.dart';

/// `gui/docs/design/a11y-i18n.md` §3 登记的完整 GUI key 清单（按模块展开 `{}`）。
const Map<String, List<String>> _designKeys = {
  'gui.app': ['title'],
  'gui.shared': [
    'current',
    'retry',
    'cancel',
    'close',
    'copy',
    'copied',
    'loading',
    'error.unknown',
    'announce.runningStarted',
    'announce.runningFinished',
    'announce.permissionArrived',
    'announce.toolFailed',
    'announce.copied',
  ],
  'gui.shell': [
    'brand',
    'newSession',
    'sessionSearch',
    'sessions',
    'recentSessions',
    'untitledChat',
    'stats.tokens',
    'stats.tooltip',
    'allSessions',
    'todos',
    'stats',
    'settings',
    'skipToMain',
    'stop',
    'sidebar.toggle',
    'inspector.toggle',
    'inspector.title',
    'theme.label',
    'theme.auto',
    'theme.light',
    'theme.dark',
    'connection.connected',
    'connection.connecting',
    'connection.disconnected',
    'connection.error',
    'connection.mcpWarning',
    'inspector.tabs.orchestrator',
    'inspector.tabs.todos',
    'inspector.tabs.stats',
    'empty.title',
    'empty.body',
    'empty.start',
    'empty.chooseDir',
    'loading.workspace',
    'loading.sessions',
    'partialFailures.mcp',
    'partialFailures.models',
  ],
  'gui.confirm': [
    'newSession.title',
    'newSession.body',
    'newSession.action',
    'switchSession.title',
    'switchSession.body',
    'switchSession.action',
    'stopRun.title',
    'stopRun.action',
    'quitRunning.title',
    'quitRunning.action',
    'bypassPermissions.title',
    'bypassPermissions.body',
    'bypassPermissions.action',
  ],
  'gui.chat': [
    'transcriptLabel',
    'role.user',
    'role.assistant',
    'role.info',
    'role.error',
    'jumpToLatest',
    'stop',
    'streaming',
    'empty.title',
    'empty.body',
    'empty.chip1',
    'empty.chip2',
    'empty.chip3',
    'empty.chip4',
    'thinking.title',
    'thinking.active',
    'thinking.duration',
    'thinking.expand',
    'thinking.collapse',
    'copy',
    'copied',
    'copyMessage',
    'copyCode',
    'copyTool',
    'code.language',
    'tool.status.pending',
    'tool.status.running',
    'tool.status.success',
    'tool.status.error',
    'tool.status.denied',
    'tool.awaitingPermission',
    'tool.input',
    'tool.output',
    'tool.emptyOutput',
    'tool.duration',
    'tool.errorOutput',
    'tool.progress',
    'tool.newFile',
    'tool.diff.added',
    'tool.diff.removed',
    'error.title',
    'error.retry',
    'error.retrying',
    'cancelled',
    'compacted',
    'task.started',
    'task.completed',
    'task.completedKilled',
    'attachmentCount',
    'assistantDone',
    'selection.copyHint',
  ],
  'gui.composer': [
    'placeholder',
    'placeholder.orchestrator',
    'disabled.hint',
    'send',
    'stop',
    'stopped',
    'thinkingChanged',
    'error.submitFailed',
    'error.compactTooShort',
    'error.unknownCommand',
    'error.orchestratorNeedsWish',
    'error.busy',
    'error.thinkingFailed',
    'shortcut.send',
    'shortcut.newline',
    'shortcut.slash',
    'shortcut.palette',
    'confirm.clear',
    'confirm.exit',
  ],
  'gui.slash': ['empty', 'source.builtin', 'source.custom', 'source.skill'],
  'gui.palette': [
    'search',
    'group.builtin',
    'group.custom',
    'group.sessions',
    'group.models',
    'hint.navigate',
    'hint.run',
    'hint.close',
  ],
  'gui.thinking': [
    'label',
    'shortLabel',
    'off',
    'low',
    'medium',
    'high',
    'max'
  ],
  'gui.cmd': [
    'help',
    'clear',
    'new',
    'mode',
    'mode.usage',
    'model',
    'model.usage',
    'thinking',
    'thinking.usage',
    'resume',
    'resume.usage',
    'compact',
    'stats',
    'context',
    'cost',
    'todos',
    'skills',
    'agents',
    'mcp',
    'doctor',
    'permissions',
    'orchestrator',
    'orchestrator.usage',
    'exit',
  ],
  'gui.dialog': [
    'common.close',
    'common.cancel',
    'common.retry',
    'common.copy',
    'common.copied',
    'common.loading',
    'common.errorPrefix',
    'common.current',
    'common.optional',
    'permission.title',
    'permission.queue',
    'permission.reason',
    'permission.modelNote',
    'permission.risk.low',
    'permission.risk.medium',
    'permission.risk.high',
    'permission.risk.low.hint',
    'permission.risk.medium.hint',
    'permission.risk.high.hint',
    'permission.inputSummary',
    'permission.redacted',
    'permission.allowOnce',
    'permission.allowAlways',
    'permission.allowAlwaysHint',
    'permission.deny',
    'permission.submitError',
    'question.title',
    'question.recommended',
    'question.other',
    'question.customPlaceholder',
    'question.submit',
    'question.empty',
    'info.title.help',
    'info.title.stats',
    'info.title.context',
    'info.title.cost',
    'info.title.doctor',
    'info.title.mcp',
    'info.title.skills',
    'info.title.agents',
    'info.title.todos',
    'info.title.permissions',
    'info.empty.mcp',
    'info.empty.skills',
    'info.empty.agents',
    'info.empty.todos',
    'info.empty.permissions',
    'model.title',
    'model.search',
    'model.useModel',
    'model.manualPlaceholder',
    'model.loadError',
    'model.empty',
    'model.switchFailed',
    'resume.title',
    'resume.search',
    'resume.eventsCount',
    'resume.newSession',
    'resume.empty',
    'resume.fork',
    'resume.switchFailed',
    'resume.updatedJustNow',
  ],
  'gui.session': ['empty', 'untitled'],
  'gui.onboarding': [
    'title',
    'tagline',
    'point1',
    'point2',
    'point3',
    'skip',
    'step.provider',
    'step.model',
    'step.key',
    'provider.anthropic',
    'provider.openai',
    'provider.compatible',
    'provider.mock',
    'provider.anthropic.desc',
    'provider.openai.desc',
    'provider.compatible.desc',
    'provider.mock.desc',
    'baseUrl',
    'baseUrlInvalid',
    'modelRequired',
    'keyDetectedEnv',
    'keyDetectedLocal',
    'keyPlaceholder',
    'keyShow',
    'keyHide',
    'keySkipHint',
    'saveFailed',
    'back',
    'next',
    'finish',
  ],
  'gui.settings': [
    'title',
    'subtitle',
    'back',
    'loadedFrom',
    'save',
    'saved',
    'advanced',
    'unsaved',
    'group.appearance',
    'group.appearance.desc',
    'group.model',
    'group.behavior',
    'group.update',
    'group.advanced',
    'group.about',
    'group.model.desc',
    'group.behavior.desc',
    'group.update.desc',
    'group.advanced.desc',
    'group.about.desc',
    'discard.title',
    'discard.confirm',
    'discard.keepEditing',
    'reset.confirm',
    'theme',
    'theme.auto',
    'theme.light',
    'theme.dark',
    'language',
    'language.auto',
    'language.zh',
    'language.en',
    'provider',
    'model',
    'baseUrl',
    'apiKeyEnv',
    'permissionMode',
    'maxTurns',
    'autoCompact',
    'compactThreshold',
    'sandbox',
    'allowPrivateFetch',
    'allowedDirs',
    'updateUrl',
    'outputStyle',
    'searchUrl',
    'fieldRequired',
    'fieldUrl',
    'fieldIntRange',
    'fieldThresholdRange',
    'saveFailed',
  ],
  'gui.orch': [
    'panel.title',
    'badge.count',
    'main.title',
    'main.wish_label',
    'main.permission_label',
    'main.agent_count',
    'wish.placeholder',
    'waiting_dispatch',
    'empty.title',
    'empty.body',
    'empty.start',
    'empty.copyCommand',
    'empty.enter_wish_hint',
    'exit',
    'action.start',
    'selected',
    'tab.label',
    'tabs.main',
    'cycle_hint',
    'nudge_pending',
    'task_preview',
    'back_to_main',
    'viewing_banner',
    'viewing_readonly',
    'perm.title',
    'status.queued',
    'status.working',
    'status.done',
    'status.cancelled',
    'status.error_prefix',
    'status.waiting_permission',
    'activity.reading_task',
    'activity.thinking',
    'activity.generating',
    'activity.organizing',
    'activity.tool_done',
    'activity.tool_failed',
    'activity.running',
    'card.role_label',
    'card.activity_label',
    'card.files_label',
    'card.more_files',
    'card.more_agents',
    'batch.summary',
    'error.load_title',
    'error.retry',
  ],
  'gui.todos': [
    'panel.title',
    'progress',
    'status.pending',
    'status.in_progress',
    'status.completed',
    'empty.title',
    'empty.body',
    'loading',
    'error.title',
    'error.retry',
  ],
  'gui.stats': [
    'panel.title',
    'group.identity',
    'group.session',
    'model',
    'provider',
    'permission_mode',
    'thinking_level',
    'context',
    'context.value',
    'tokens',
    'tokens.input',
    'tokens.output',
    'tokens.cache_read',
    'tokens.cache_write',
    'tokens.total',
    'cost',
    'compactions',
    'session_id',
    'session_path',
    'cwd',
    'messages',
    'age',
    'subagent_usage',
    'copy',
    'copied',
    'empty.title',
    'error.title',
    'error.retry',
  ],
};

List<String> _expectedKeys() => [
      for (final entry in _designKeys.entries)
        for (final suffix in entry.value) '${entry.key}.$suffix',
    ];

final RegExp _cjk = RegExp(r'[㐀-䶿一-鿿豈-﫿、-〿！-～]');
final RegExp _placeholder = RegExp(r'\{(\w+)\}');

Set<String> _placeholders(String text) =>
    _placeholder.allMatches(text).map((m) => m.group(1)!).toSet();

void main() {
  tearDown(() => I18n.setOverride(null));

  test('设计稿清单 key 无重复且全部登记在 kGuiMessages', () {
    final expected = _expectedKeys();
    expect(expected.toSet().length, expected.length, reason: '清单内存在重复 key');
    expect(expected.length, 405);
    expect(_designKeys.keys.every((ns) => ns.startsWith('gui.')), isTrue);

    final actual = kGuiMessages.keys.toSet();
    final missing = expected.where((k) => !actual.contains(k)).toList();
    expect(missing, isEmpty, reason: '缺失 key: $missing');
    final extra = actual.difference(expected.toSet());
    expect(extra, isEmpty, reason: '未登记 key: $extra');
    expect(kGuiMessages.length, expected.length);
  });

  test('每个 gui key 的 zh 与 en 均存在且非空', () {
    for (final key in _expectedKeys()) {
      final entry = kGuiMessages[key];
      expect(entry, isNotNull, reason: key);
      final zh = entry!['zh'];
      final en = entry['en'];
      expect(zh, isNotNull, reason: '$key 缺少 zh');
      expect(en, isNotNull, reason: '$key 缺少 en');
      expect(zh!.trim(), isNotEmpty, reason: '$key zh 为空');
      expect(en!.trim(), isNotEmpty, reason: '$key en 为空');
      expect(entry.keys.toSet(), {'zh', 'en'}, reason: '$key 键集合异常');
      expect(zh, isNot(key), reason: '$key zh 回退到了 key 名');
      expect(en, isNot(key), reason: '$key en 回退到了 key 名');
    }
  });

  test('en 文案不混入中文或全角标点，且不含感叹号', () {
    for (final key in _expectedKeys()) {
      final entry = kGuiMessages[key]!;
      expect(_cjk.hasMatch(entry['en']!), isFalse,
          reason: '$key en 混入中文: ${entry['en']}');
      expect(entry['en']!.contains('!'), isFalse, reason: '$key en 含感叹号');
      expect(entry['zh']!.contains('！'), isFalse, reason: '$key zh 含感叹号');
    }
  });

  test('zh 与 en 的 {vars} 占位符集合一致', () {
    for (final key in _expectedKeys()) {
      final entry = kGuiMessages[key]!;
      expect(_placeholders(entry['zh']!), _placeholders(entry['en']!),
          reason: '$key 占位符不一致');
    }
  });

  test('tr 按语言返回 gui 文案并替换占位符', () {
    I18n.setOverride('zh');
    expect(tr('gui.composer.send'), '发送');
    expect(tr('gui.chat.attachmentCount', vars: {'count': '3'}), '3 个附件');
    expect(tr('gui.todos.progress', vars: {'done': '2', 'total': '7'}), '2/7');

    I18n.setOverride('en');
    expect(tr('gui.composer.send'), 'Send');
    expect(
        tr('gui.chat.attachmentCount', vars: {'count': '3'}), '3 attachments');
    expect(tr('gui.todos.progress', vars: {'done': '2', 'total': '7'}), '2/7');

    for (final key in _expectedKeys()) {
      I18n.setOverride('zh');
      expect(tr(key).trim(), isNotEmpty, reason: '$key zh 经 tr 为空');
      expect(tr(key), isNot(key), reason: '$key zh 经 tr 缺失');
      I18n.setOverride('en');
      expect(tr(key).trim(), isNotEmpty, reason: '$key en 经 tr 为空');
      expect(tr(key), isNot(key), reason: '$key en 经 tr 缺失');
    }
  });

  test('未知 key 回退为 key 名，既有非 gui 文案不变', () {
    I18n.setOverride('zh');
    expect(tr('gui.not.a.real.key'), 'gui.not.a.real.key');
    expect(tr('totally.unknown'), 'totally.unknown');
    expect(tr('cmd.help'), '显示帮助');
    expect(tr('thinking.level.medium'), '中');
    expect(
      tr('session.entered', vars: {'id': 's1', 'n': '2'}),
      allOf(contains('s1'), contains('2 条记录')),
    );

    I18n.setOverride('en');
    expect(tr('gui.not.a.real.key'), 'gui.not.a.real.key');
    expect(tr('totally.unknown'), 'totally.unknown');
    expect(tr('cmd.help'), 'Show help');
    expect(tr('thinking.level.medium'), 'Medium');
  });
}
