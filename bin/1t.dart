import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/src/acp/acp_server.dart';
import 'package:one_t_code/src/app/bootstrap.dart';
import 'package:one_t_code/src/app/onboarding.dart';
import 'package:one_t_code/src/config/settings.dart';
import 'package:one_t_code/src/core/errors.dart';
import 'package:one_t_code/src/core/events.dart';
import 'package:one_t_code/src/core/version.dart';
import 'package:one_t_code/src/extensions/plugins.dart';
import 'package:one_t_code/src/headless/exec.dart';
import 'package:one_t_code/src/headless/plain.dart';
import 'package:one_t_code/src/sandbox/sandbox.dart';
import 'package:one_t_code/src/update/updater.dart';
import 'package:one_t_code/src/sessions/store.dart';
import 'package:one_t_code/src/tui/app.dart';
import 'package:one_t_code/src/tui/splash.dart';
import 'package:one_t_code/src/tui/terminal.dart';

const version = appVersion;

const _usage = '''
1t-code $version — TUI 优先的 coding agent harness

用法：
  1t                                    启动全屏 TUI（默认）
  1t --resume <session-id>              恢复历史会话并进入 TUI
  1t exec "<任务>" [选项]                非交互执行（适合脚本 / CI）
  1t resume <session-id> --print ["补充"] 恢复会话并无交互执行
  1t sessions list                      列出历史会话
  1t sessions search <关键词>            搜索会话内容
  1t sessions fork <session-id>         分叉会话
  1t sessions export <session-id>       导出会话事件（JSONL）
  1t sessions rewind <session-id> <seq> 回退会话到指定 seq（恢复文件快照）
  1t --plain                            无光标控制的线性 REPL（受限终端 / 读屏）
  1t acp                                以 Agent Client Protocol 服务端运行（stdio）
  1t plugins list|install <dir>|remove <name>  管理本地插件
  1t update [--apply]                   检查（并安装）新版本（需配置 updateUrl 或 --update-url）
  1t doctor                             环境与能力自检
  1t version                            显示版本

通用选项：
  --cwd <dir>              工作目录（默认当前目录）
  --provider <name>        anthropic | openai | openai-compatible | mock
  --model <name>           模型名
  --mode <mode>            default | acceptEdits | plan | bypassPermissions
  --max-turns <n>          单轮最大模型调用次数
  --plain                  使用线性 REPL（无全屏 TUI）
  --orchestrator           启动即进入 Orchestrator 多 agent 许愿式编程模式
  --no-splash              跳过启动动画
  --no-mcp                 不连接 MCP 服务器
  --timeout <seconds>      exec 超时上限（超时取消并返回退出码 3）
  --force                  plugins install 时覆盖同名插件
  --update-url <url>       update 检查使用的清单地址（默认取配置 updateUrl）

exec 选项：
  --output-format <fmt>    text（默认）| json | stream-json
  --resume <id>            从会话继续

环境变量：ANTHROPIC_API_KEY / OPENAI_API_KEY / ONE_T_API_KEY / ONE_T_PROVIDER / ONE_T_MODEL / ONE_T_BASE_URL / ONE_T_HOME / ONE_T_SEARCH_URL

TUI 内常用命令：
  /model                 从当前 API 获取全部模型并打开选择器切换（/model <name> 直接指定）
  /mode                  查看/切换模式：default|acceptEdits|auto|plan|bypassPermissions|orchestrator
  /orchestrator <愿望>   开启 Orchestrator 多 agent 许愿式编程模式（也可 /orchestrator on 或 --orchestrator）
  /resume                打开会话选择器恢复历史会话
  /help                  查看全部命令与快捷键
''';

class _Args {
  final List<String> positional = [];
  final Map<String, String> flags = {};
  final Set<String> boolFlags = {};
  static const valueFlags = {
    'cwd', 'provider', 'model', 'mode', 'max-turns', 'resume', 'output-format', 'session-id', 'timeout', 'update-url',
  };
  static const switches = {'no-mcp', 'no-sandbox', 'no-splash', 'orchestrator', 'print', 'help', 'version', 'plain', 'allow-private-fetch', 'force', 'apply'};

  static _Args parse(List<String> argv) {
    final a = _Args();
    var i = 0;
    while (i < argv.length) {
      final arg = argv[i];
      if (arg == '-h') {
        a.boolFlags.add('help');
        i++;
      } else if (arg == '-V') {
        a.boolFlags.add('version');
        i++;
      } else if (arg.startsWith('--')) {
        final eq = arg.indexOf('=');
        final name = eq < 0 ? arg.substring(2) : arg.substring(2, eq);
        if (valueFlags.contains(name)) {
          if (eq >= 0) {
            a.flags[name] = arg.substring(eq + 1);
            i++;
          } else if (i + 1 < argv.length) {
            a.flags[name] = argv[i + 1];
            i += 2;
          } else {
            throw '选项 --$name 缺少参数';
          }
        } else if (switches.contains(name)) {
          a.boolFlags.add(name);
          i++;
        } else {
          throw '未知选项：$arg';
        }
      } else if (arg == '-p') {
        // Claude Code 风格的 -p：等价于 exec --output-format text
        a.boolFlags.add('print');
        i++;
      } else {
        a.positional.add(arg);
        i++;
      }
    }
    return a;
  }

  String? operator [](String name) => flags[name];
  bool has(String name) => boolFlags.contains(name);
}

Future<void> main(List<String> argv) async {
  if (argv.isNotEmpty && argv.first == '--finish-update' && argv.length >= 3) {
    await _finishUpdate(argv);
    return;
  }
  final _Args args;
  try {
    args = _Args.parse(argv);
  } on String catch (e) {
    stderr.writeln('参数错误：$e\n');
    stderr.writeln(_usage);
    exit(64);
  }
  if (args.has('help')) {
    stdout.writeln(_usage);
    exit(0);
  }
  if (args.has('version')) {
    stdout.writeln('1t-code $version');
    exit(0);
  }
  final cwd = args['cwd'] ?? Directory.current.path;
  final mode = args['mode'] == null ? null : PermissionMode.parse(args['mode']);
  final maxTurns = args['max-turns'] == null ? null : int.tryParse(args['max-turns']!);

  var command = 'tui';
  var positional = List<String>.from(args.positional);
  if (positional.isNotEmpty) {
    const commands = {'tui', 'exec', 'resume', 'sessions', 'acp', 'doctor', 'version', 'help', 'plugins', 'update'};
    if (commands.contains(positional.first)) {
      command = positional.removeAt(0);
    } else if (args.has('print')) {
      command = 'exec';
    } else {
      // 未知子命令：提示并退出
      stderr.writeln('未知命令：${positional.first}\n');
      stderr.writeln(_usage);
      exit(64);
    }
  }

  try {
    switch (command) {
      case 'help':
        stdout.writeln(_usage);
      case 'version':
        stdout.writeln('1t-code $version');
      case 'doctor':
        await _doctor(cwd);
      case 'plugins':
        exit(await _plugins(positional, args));
      case 'update':
        exit(await _update(args, cwd));
      case 'exec':
        exit(await _exec(args, cwd, mode, maxTurns, positional));
      case 'resume':
        exit(await _resume(args, cwd, mode, maxTurns, positional));
      case 'tui':
        exit(await _tui(args, cwd, mode, maxTurns));
      case 'sessions':
        exit(await _sessions(args, positional));
      case 'acp':
        final server = AcpServer(defaultCwd: cwd);
        final r = await server.run();
        exit(r.code);
      default:
        stdout.writeln(_usage);
    }
  } on Object catch (e) {
    stderr.writeln('错误：$e');
    exit(1);
  }
}

Future<Settings> _loadSettings(_Args args, String cwd) async {
  var s = await Settings.load(cwd);
  if (args['provider'] != null) {
    s = s.copyWith(provider: args['provider']);
    // 只切换 provider 时使用该 provider 的默认模型，避免沿用上一个 provider 的模型名
    if (args['model'] == null) s = s.copyWith(model: s.providerConfig.defaultModel ?? '');
  }
  if (args['model'] != null) s = s.copyWith(model: args['model']);
  if (args.has('no-sandbox')) s = s.copyWith(sandbox: false);
  return s;
}

Future<int> _exec(_Args args, String cwd, PermissionMode? mode, int? maxTurns, List<String> positional) async {
  final prompt = positional.join(' ').trim();
  if (prompt.isEmpty) {
    stderr.writeln('用法：1t exec "<任务>"（缺少任务描述）');
    return 64;
  }
  final fmt = args['output-format'] ?? 'text';
  if (!['text', 'json', 'stream-json'].contains(fmt)) {
    stderr.writeln('未知输出格式：$fmt（支持 text | json | stream-json）');
    return 64;
  }
  final settings = await _loadSettings(args, cwd);
  final mock = settings.provider == 'mock' ? echoMock(prompt) : null;
  Duration? timeout;
  if (args['timeout'] != null) {
    final secs = int.tryParse(args['timeout']!);
    if (secs == null || secs <= 0) {
      stderr.writeln('--timeout 必须是正整数秒');
      return 64;
    }
    timeout = Duration(seconds: secs);
  }
  final result = await runHeadless(
    cwd: cwd,
    prompt: prompt,
    outputFormat: fmt,
    mode: mode,
    maxTurns: maxTurns,
    model: args['model'],
    provider: args['provider'],
    resume: args['resume'],
    settings: settings,
    mock: mock,
    loadMcp: !args.has('no-mcp'),
    timeout: timeout,
  );
  return result.exitCode;
}

Future<int> _resume(_Args args, String cwd, PermissionMode? mode, int? maxTurns, List<String> positional) async {
  if (positional.isEmpty) {
    stderr.writeln('用法：1t resume <session-id> [--print] ["补充任务"]');
    return 64;
  }
  final sid = positional.removeAt(0);
  if (args.has('print')) {
    final settings = await _loadSettings(args, cwd);
    final result = await runHeadless(
      cwd: cwd,
      prompt: positional.join(' ').trim().isEmpty ? '继续上次未完成的任务' : positional.join(' '),
      outputFormat: args['output-format'] ?? 'text',
      mode: mode,
      maxTurns: maxTurns,
      model: args['model'],
      resume: sid,
      settings: settings,
      loadMcp: !args.has('no-mcp'),
    );
    return result.exitCode;
  }
  return _tui(args, cwd, mode, maxTurns, resumeSessionId: sid);
}

Future<int> _tui(_Args args, String cwd, PermissionMode? mode, int? maxTurns, {String? resumeSessionId}) async {
  var settings = await _loadSettings(args, cwd);
  final interactive = stdout.hasTerminal && stdin.hasTerminal;

  Future<void> pauseForExit() async {
    if (!interactive) return;
    stdout.write('按回车键退出…');
    stdin.readLineSync();
  }

  /// 双击启动 / 首次运行且缺少 provider 配置时进入配置向导；其余错误在 TTY 中停住窗口。
  Future<Settings?> tryOnboard(Object error) async {
    if (!interactive) return null;
    final he = asHarnessError(error);
    if (he is AuthError || he is ConfigError) {
      return runSetupWizard(cwd: cwd, reason: he.userMessage());
    }
    return null;
  }

  if (args.has('plain') || !interactive) {
    // 非 TTY 或显式 --plain：走线性 REPL，不输出光标控制序列
    final mock = settings.provider == 'mock' ? echoMock('(plain)') : null;
    return runPlainRepl(
      cwd: cwd,
      settings: settings,
      mock: mock,
      resumeSessionId: resumeSessionId ?? args['resume'],
      modelOverride: args['model'],
      modeOverride: mode,
      maxTurnsOverride: maxTurns,
      loadMcp: !args.has('no-mcp'),
      interactive: stdin.hasTerminal,
    );
  }

  // 交互式全屏 TUI 启动动画（仅首次启动；非 TTY / --plain / --no-splash 跳过）
  if (!args.has('plain') && (Platform.environment['ONE_T_NO_SPLASH'] ?? '') != '1' && !args.has('no-splash')) {
    try {
      await playStartupSplash();
    } on Object {
      // 动画失败不影响正常启动
    }
  }

  var currentCwd = cwd;
  String? resumeId = resumeSessionId ?? args['resume'];
  // stdin 只能被订阅一次：整个 TUI 生命周期共用一份广播输入流，/resume 重建 TUI 时复用
  final sharedInput = SharedInput();
  try {
    while (true) {
      late TuiApp app;
      Future<AppBundle> build(Settings s) => bootstrap(
            cwd: currentCwd,
            settings: s,
            resumeSessionId: resumeId,
            modelOverride: args['model'],
            modeOverride: mode,
            maxTurnsOverride: maxTurns,
            loadMcp: !args.has('no-mcp'),
            onStatus: (m) => stderr.writeln('[1t] $m'),
            askUser: (q, o) => app.askUser(q, o),
          );

      AppBundle bundle;
      try {
        bundle = await build(settings);
      } on Object catch (e) {
        final onboarded = await tryOnboard(e);
        if (onboarded == null) {
          stderr.writeln('启动失败：${asHarnessError(e).userMessage()}');
          await pauseForExit();
          return 1;
        }
        settings = onboarded;
        try {
          bundle = await build(settings);
        } on Object catch (e2) {
          stderr.writeln('启动失败：${asHarnessError(e2).userMessage()}');
          await pauseForExit();
          return 1;
        }
      }
      if (!sharedInput.started) sharedInput.start(stdin);
      app = TuiApp(bundle, inputStream: sharedInput.stream, startOrchestratorMode: args.has('orchestrator'));
      TuiSwitch? next;
      try {
        next = await app.run();
      } on Object catch (e) {
        stderr.writeln('运行异常：$e');
        await sharedInput.close();
        await pauseForExit();
        return 1;
      }
      if (next == null) return 0;
      // 用户在会话选择器中选了另一个会话：以该会话的目录与会话 ID 重新启动 TUI
      resumeId = next.sessionId;
      currentCwd = next.cwd.trim().isEmpty || !Directory(next.cwd).existsSync() ? cwd : next.cwd;
    }
  } finally {
    await sharedInput.close();
  }
}

Future<int> _sessions(_Args args, List<String> positional) async {
  final sub = positional.isEmpty ? 'list' : positional.first;
  final rest = positional.length > 1 ? positional.sublist(1) : <String>[];
  switch (sub) {
    case 'list':
      final sessions = await SessionStore.listSessions();
      if (sessions.isEmpty) {
        stdout.writeln('暂无历史会话');
        return 0;
      }
      for (final m in sessions) {
        stdout.writeln(
            '${m.sessionId}  ${m.updatedAt.toLocal().toIso8601String().substring(0, 16)}  ${m.eventCount} 条事件  ${m.title}');
      }
      return 0;
    case 'search':
      if (rest.isEmpty) {
        stderr.writeln('用法：1t sessions search <关键词>');
        return 64;
      }
      final hits = await SessionStore.searchSessions(rest.join(' '));
      if (hits.isEmpty) {
        stdout.writeln('未找到匹配的会话');
        return 0;
      }
      for (final h in hits) {
        stdout.writeln('${h.meta.sessionId}  ${h.meta.title}\n  …${h.snippet}…');
      }
      return 0;
    case 'fork':
      if (rest.isEmpty) {
        stderr.writeln('用法：1t sessions fork <session-id>');
        return 64;
      }
      final store = await SessionStore.open(rest.first);
      final forked = await store.fork();
      stdout.writeln('已分叉：${forked.sessionId}（来自 ${store.sessionId}）');
      return 0;
    case 'export':
      if (rest.isEmpty) {
        stderr.writeln('用法：1t sessions export <session-id>');
        return 64;
      }
      final store = await SessionStore.open(rest.first);
      final events = await store.loadEvents();
      for (final e in events) {
        stdout.writeln(e.toJsonLine());
      }
      return 0;
    case 'rewind':
      if (rest.length < 2) {
        stderr.writeln('用法：1t sessions rewind <session-id> <seq>');
        return 64;
      }
      final store = await SessionStore.open(rest[0]);
      final seq = int.tryParse(rest[1]);
      if (seq == null) {
        stderr.writeln('seq 必须是整数');
        return 64;
      }
      final kept = await store.rewindTo(seq);
      stdout.writeln('已回退到 seq=$seq：保留 ${kept.length} 条事件，之后的文件修改已恢复');
      return 0;
    default:
      stderr.writeln('未知 sessions 子命令：$sub（支持 list | search | fork | export | rewind）');
      return 64;
  }
}

Future<int> _plugins(List<String> positional, _Args args) async {
  final sub = positional.isEmpty ? 'list' : positional.first;
  final rest = positional.length > 1 ? positional.sublist(1) : <String>[];
  switch (sub) {
    case 'list':
      final list = await listPlugins();
      if (list.isEmpty) {
        stdout.writeln('未安装插件（目录：~/.1t-code/plugins/<name>/，含 skills/ commands/ agents/ 与可选 plugin.json）');
        return 0;
      }
      for (final p in list) {
        stdout.writeln('${p.name} ${p.version}  ${p.description}');
        stdout.writeln('  dir: ${p.dir}');
        stdout.writeln('  skills: ${p.skills.join(', ')}  commands: ${p.commands.join(', ')}  agents: ${p.agents.join(', ')}');
      }
      return 0;
    case 'install':
      if (rest.isEmpty) {
        stderr.writeln('用法：1t plugins install <插件目录> [--force]');
        return 64;
      }
      try {
        final name = await installPlugin(rest.first, force: args.has('force'));
        stdout.writeln('已安装插件 $name 到 ~/.1t-code/plugins/$name（下次启动 1t 生效）');
        return 0;
      } on Object catch (e) {
        stderr.writeln('安装失败：$e');
        return 1;
      }
    case 'remove':
      if (rest.isEmpty) {
        stderr.writeln('用法：1t plugins remove <名称>');
        return 64;
      }
      final ok = await removePlugin(rest.first);
      stdout.writeln(ok ? '已移除插件 ${rest.first}' : '未找到插件 ${rest.first}');
      return ok ? 0 : 1;
    default:
      stderr.writeln('未知 plugins 子命令：$sub（支持 list | install | remove）');
      return 64;
  }
}

/// 新版本程序被旧进程启动后执行：等待旧进程退出，用自身替换旧可执行文件，再以原参数启动新程序。
Future<void> _finishUpdate(List<String> argv) async {
  final target = argv[1];
  final oldPid = int.tryParse(argv[2]) ?? 0;
  final rest = argv.sublist(3);
  final self = Platform.resolvedExecutable;
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  var replaced = false;
  while (DateTime.now().isBefore(deadline)) {
    try {
      final tmp = '$target.updating';
      final tmpFile = File(tmp);
      if (await tmpFile.exists()) await tmpFile.delete();
      await File(self).copy(tmp);
      if (await File(target).exists()) await File(target).delete();
      await tmpFile.rename(target);
      replaced = true;
      break;
    } on FileSystemException {
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
  }
  if (!replaced) {
    stderr.writeln('更新失败：无法替换 $target（旧进程 $oldPid 可能仍在运行）');
    exit(1);
  }
  try {
    final old = File('$target.old');
    if (await old.exists()) await old.delete();
  } on FileSystemException {
    // 旧备份清理失败不影响启动
  }
  await Process.start(target, rest, mode: ProcessStartMode.detached, workingDirectory: Directory.current.path);
  exit(0);
}

Future<int> _update(_Args args, String cwd) async {
  final settings = await Settings.load(cwd);
  final envUrl = Platform.environment['ONE_T_UPDATE_URL']?.trim();
  final url = args['update-url'] ??
      settings.updateUrl ??
      ((envUrl != null && envUrl.isNotEmpty) ? envUrl : defaultUpdateManifestUrl);
  final exe = Platform.resolvedExecutable;
  final r = await runUpdate(
    currentVersion: version,
    manifestUrl: url,
    currentExe: exe,
    apply: args.has('apply'),
  );
  (r.exitCode == 0 ? stdout : stderr).writeln(r.message);
  return r.exitCode;
}

Future<void> _doctor(String cwd) async {
  final s = await Settings.load(cwd);
  final sandbox = await Sandbox.detect();
  final sessions = await SessionStore.listSessions();
  final sb = StringBuffer()
    ..writeln('1t-code $version doctor')
    ..writeln('platform    : ${Platform.operatingSystem} ${Platform.operatingSystemVersion}')
    ..writeln('dart        : ${Platform.version.split(' ').first}')
    ..writeln('cwd         : $cwd')
    ..writeln('provider    : ${s.provider} (${s.providerConfig.type})  model: ${s.effectiveModel}')
    ..writeln('sandbox     : ${sandbox.summary}')
    ..writeln('settings    : ${s.loadedFrom.isEmpty ? '(none)' : s.loadedFrom.join(', ')}')
    ..writeln('sessions    : ${sessions.length} 个');
  final key = switch (s.providerConfig.type) {
    'anthropic' => Platform.environment['ANTHROPIC_API_KEY'] ?? Platform.environment['ONE_T_API_KEY'],
    'openai' => Platform.environment['OPENAI_API_KEY'] ?? Platform.environment['ONE_T_API_KEY'],
    _ => Platform.environment['ONE_T_API_KEY'] ?? Platform.environment['OPENAI_API_KEY'],
  };
  sb.writeln('api key     : ${s.providerConfig.type == 'mock' || s.provider == 'mock' ? '(mock 不需要)' : (key != null && key.isNotEmpty ? '已设置' : '未设置')}');
  stdout.writeln(sb.toString().trimRight());
}

// 保持 import 使用（jsonEncode 供未来扩展）
// ignore: unused_element
String _pretty(Object? v) => const JsonEncoder.withIndent('  ').convert(v);
