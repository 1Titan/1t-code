import 'dart:io';

import '../config/credentials.dart';
import '../config/settings.dart';
import '../context/context.dart' show userDataHome;

/// 首次运行配置向导：短文案、分步引导；长文本自动折行，边框宽度恒定。
/// 返回保存后的 Settings；用户取消时返回 null。
Future<Settings?> runSetupWizard({
  required String cwd,
  String? reason,
  String? Function()? readLine,
  IOSink? out,
  String? userHome,
}) async {
  final o = out ?? stdout;
  final read = readLine ?? (() => stdin.readLineSync());
  final sep = Platform.pathSeparator;
  final dh = userDataHome(home: userHome);
  final ansi = identical(o, stdout) && stdout.hasTerminal && (Platform.environment['NO_COLOR'] ?? '').isEmpty;
  String paint(String code, String text) => ansi ? '$code$text\x1b[0m' : text;
  String bold(String s) => paint('\x1b[1m', s);
  String cyan(String s) => paint('\x1b[36m', s);
  String dim(String s) => paint('\x1b[2m', s);
  String green(String s) => paint('\x1b[32m', s);

  const boxWidth = 60;
  const inner = boxWidth - 4;

  /// 绘制定宽边框，内容（纯文本）按显示宽度自动折行，保证边框对齐不溢出。
  void box(String title, List<String> lines) {
    final titleText = ' $title ';
    final fill = boxWidth - 3 - _displayWidth(titleText);
    o.writeln(dim('╭─') + cyan(bold(titleText)) + dim('${'─' * (fill < 0 ? 0 : fill)}╮'));
    for (final raw in lines) {
      for (final wrapped in _wrapPlain(raw, inner)) {
        final pad = inner - _displayWidth(wrapped);
        o.writeln('${dim('│')} $wrapped${' ' * (pad > 0 ? pad : 0)} ${dim('│')}');
      }
    }
    o.writeln(dim('╰${'─' * (boxWidth - 2)}╯'));
  }

  String? ask(String prompt) {
    o.write(cyan('  › ') + '$prompt：');
    final s = read();
    return s?.trim();
  }

  o.writeln('');
  box('1t-code · 首次运行引导', [
    '欢迎使用 1t-code！',
    if (reason != null && reason.trim().isNotEmpty) reason.trim(),
    '先完成模型设置，回车可退出。',
  ]);

  o.writeln('');
  o.writeln('  ${bold('1/3 选择提供方')}');
  o.writeln('    1) Anthropic    Claude Sonnet / Opus');
  o.writeln('    2) OpenAI       GPT / Codex');
  o.writeln('    3) 兼容端点     DeepSeek / Qwen / Ollama 等');
  o.writeln('    4) Mock 演示    无需 API Key');
  final choice = ask('请选择 [1-4]');
  if (choice == null || choice.isEmpty) {
    o.writeln(dim('  已取消。'));
    return null;
  }

  if (choice == '4') {
    await Settings.saveUserSettings({'provider': 'mock', 'model': 'mock-1'}, userHome: userHome);
    o.writeln('');
    box('配置', [
      '提供方  mock（演示模式，不调用真实模型）',
      '模型    mock-1',
      '文件    $dh${sep}settings.json',
    ]);
    o.writeln(green('  ✓ 已启用 Mock 演示模式，写入 $dh${sep}settings.json'));
    o.writeln(dim('  之后重新启动进入向导选 1–3 可切换真实 provider。'));
    return Settings.load(cwd, home: userHome, dataHomeOverride: userHome != null ? dh : null);
  }

  late String provider;
  late String defaultModel;
  switch (choice) {
    case '1':
      provider = 'anthropic';
      defaultModel = 'claude-sonnet-4-5';
    case '2':
      provider = 'openai';
      defaultModel = 'gpt-5-codex';
    case '3':
      provider = 'openai-compatible';
      defaultModel = '';
    default:
      o.writeln('  无效选择：$choice（请输入 1-4）');
      return null;
  }

  o.writeln('');
  o.writeln('  ${bold('2/3 模型与端点')}');
  String? baseUrl;
  if (provider == 'openai-compatible') {
    baseUrl = ask('baseUrl（如 http://localhost:11434/v1）');
    if (baseUrl == null || baseUrl.isEmpty) {
      o.writeln('  未填写 baseUrl，已取消。');
      return null;
    }
    final m = ask('模型名（如 deepseek-chat / qwen3-coder）');
    if (m == null || m.isEmpty) {
      o.writeln('  未填写模型名，已取消。');
      return null;
    }
    defaultModel = m;
  } else {
    final model = ask('模型名（默认 $defaultModel）');
    defaultModel = (model == null || model.isEmpty) ? defaultModel : model;
  }
  final effectiveModel = defaultModel;
  final baseShown = baseUrl ?? '默认';

  o.writeln('');
  o.writeln('  ${bold('3/3 API Key')}');
  final envName = switch (provider) {
    'anthropic' => 'ANTHROPIC_API_KEY',
    'openai' => 'OPENAI_API_KEY',
    _ => 'ONE_T_API_KEY',
  };
  final creds = CredentialStore(home: userHome);
  final envKey = Platform.environment[envName];
  final savedKey = creds.get(envName);
  String keyStatus;
  if (envKey != null && envKey.isNotEmpty) {
    keyStatus = '环境变量 $envName';
    o.writeln('  ${green('✓')} 已检测到环境变量 $envName');
  } else if (savedKey != null && savedKey.isNotEmpty) {
    keyStatus = '本地凭据 $envName';
    o.writeln('  ${green('✓')} 已检测到本地凭据 $envName');
  } else {
    o.writeln('  未检测到 $envName。');
    final key = ask('API Key（留空稍后设置）');
    if (key != null && key.isNotEmpty) {
      creds.save(envName, key);
      final shown = key.length <= 8 ? '***' : '${key.substring(0, 4)}…${key.substring(key.length - 4)}';
      keyStatus = '已保存 $shown';
      o.writeln('  ${green('✓')} 已保存到 ${creds.path}（$shown）；环境变量 $envName 优先。');
    } else {
      keyStatus = '未设置';
      o.writeln('  已跳过 API Key：请设置环境变量 $envName，或在 $dh${sep}credentials.json 中配置。');
    }
  }

  final providerEntry = <String, dynamic>{
    'type': provider == 'openai-compatible' ? 'openai-compatible' : provider,
    if (baseUrl != null) 'baseUrl': baseUrl,
    'apiKeyEnv': envName,
    if (effectiveModel.isNotEmpty) 'defaultModel': effectiveModel,
  };
  await Settings.saveUserSettings({
    'provider': provider,
    'model': effectiveModel,
    'providers': {provider: providerEntry},
  }, userHome: userHome);

  o.writeln('');
  box('配置完成', [
    '提供方  $provider',
    '模型    ${effectiveModel.isEmpty ? '（默认）' : effectiveModel}',
    '端点    $baseShown',
    'API Key $keyStatus',
    '文件    $dh${sep}settings.json',
  ]);
  o.writeln(green('  ✓ 已保存配置到 $dh${sep}settings.json：provider=$provider，model=${effectiveModel.isEmpty ? '（默认）' : effectiveModel}'));
  o.writeln(dim('  重新运行 `1t` 开始对话。'));
  return Settings.load(cwd, home: userHome, dataHomeOverride: userHome != null ? dh : null);
}

int _runeWidth(int r) {
  if (r >= 0x1100 &&
      (r <= 0x115f ||
          (r >= 0x2e80 && r <= 0xa4cf) ||
          (r >= 0xac00 && r <= 0xd7a3) ||
          (r >= 0xf900 && r <= 0xfaff) ||
          (r >= 0xfe30 && r <= 0xfe4f) ||
          (r >= 0xff00 && r <= 0xff60) ||
          (r >= 0xffe0 && r <= 0xffe6) ||
          (r >= 0x20000 && r <= 0x3fffd))) {
    return 2;
  }
  return 1;
}

int _displayWidth(String s) {
  var w = 0;
  for (final r in s.runes) {
    w += _runeWidth(r);
  }
  return w;
}

/// 按显示宽度折行（纯文本，不切断宽字符）。
List<String> _wrapPlain(String text, int width) {
  if (text.isEmpty) return const [''];
  final out = <String>[];
  final sb = StringBuffer();
  var w = 0;
  for (final r in text.runes) {
    final rw = _runeWidth(r);
    if (w + rw > width && sb.isNotEmpty) {
      out.add(sb.toString());
      sb.clear();
      w = 0;
    }
    sb.writeCharCode(r);
    w += rw;
  }
  if (sb.isNotEmpty || out.isEmpty) out.add(sb.toString());
  return out;
}
