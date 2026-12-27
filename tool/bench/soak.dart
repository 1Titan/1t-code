import 'dart:async';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';

/// 内存浸泡测试：循环执行完整引擎回合 + 会话读写 + TUI 渲染，周期采样 RSS。
/// 用法：
///   dart run tool/bench/soak.dart                          # 默认 60 秒快速冒烟
///   dart run tool/bench/soak.dart --minutes 480            # 完整 8 小时浸泡
///   dart run tool/bench/soak.dart --seconds 30 --warmup 0.25 --max-growth-mb 40
/// 退出码：0 = 预热后 RSS 增长未超过阈值；1 = 超过阈值（疑似泄漏）。
Future<void> main(List<String> argv) async {
  var seconds = 60.0;
  var warmupFraction = 0.25;
  var sampleMs = 1000;
  var maxGrowthMb = 40.0;
  var rotateEvery = 40; // 每 N 轮换一个新会话，避免会话历史无限增长掩盖真实泄漏
  for (var i = 0; i < argv.length; i++) {
    final v = i + 1 < argv.length ? argv[i + 1] : '';
    switch (argv[i]) {
      case '--seconds':
        seconds = double.tryParse(v) ?? seconds;
        i++;
      case '--minutes':
        seconds = (double.tryParse(v) ?? 1) * 60;
        i++;
      case '--warmup':
        warmupFraction = (double.tryParse(v) ?? warmupFraction).clamp(0.0, 0.8);
        i++;
      case '--sample-ms':
        sampleMs = int.tryParse(v) ?? sampleMs;
        i++;
      case '--max-growth-mb':
        maxGrowthMb = double.tryParse(v) ?? maxGrowthMb;
        i++;
      case '--rotate-every':
        rotateEvery = int.tryParse(v) ?? rotateEvery;
        i++;
      default:
        break;
    }
  }
  stdout.writeln('1t-code 内存浸泡测试：${seconds.toStringAsFixed(0)} 秒（预热 ${(warmupFraction * 100).toStringAsFixed(0)}%，阈值 +${maxGrowthMb.toStringAsFixed(0)}MB，每 $rotateEvery 轮换会话）');
  final root = await Directory.systemTemp.createTemp('1t_soak_');
  final home = '${root.path}/home';
  File('${root.path}/data.txt').writeAsStringSync('soak data line\n' * 20);

  final transcript = TranscriptModel();
  final renderer = FrameRenderer();
  final screen = Screen(cols: 120, rows: 40);
  final rssSamples = <({double t, int rssMb})>[];
  final sw = Stopwatch()..start();
  final deadline = Duration(milliseconds: (seconds * 1000).round());

  var iterations = 0;
  var engineTurns = 0;
  var sessions = 0;
  Engine? engine;
  SessionStore? store;
  StreamSubscription<AgentEvent>? sub;

  Future<void> newSession() async {
    await sub?.cancel();
    await engine?.dispose();
    store = await SessionStore.create(cwd: root.path, model: 'mock-1', provider: 'mock', home: home);
    sessions++;
    final e = Engine(EngineOptions(
      cwd: root.path,
      settings: Settings(provider: 'mock', model: 'mock-1', maxTurns: 10, compactThreshold: 0.9),
      provider: MockProvider(const [
        MockTurn(toolCalls: [
          (id: 'r1', name: 'Read', input: {'file_path': 'data.txt'})
        ]),
        MockTurn(text: '已完成读取并总结：data.txt 包含 20 行 soak data line。', inputTokens: 120, outputTokens: 60),
        MockTurn(toolCalls: [
          (id: 'g1', name: 'Glob', input: {'pattern': '*.txt'})
        ]),
        MockTurn(text: '目录里有 data.txt。', inputTokens: 100, outputTokens: 40),
      ]),
      store: store!,
      tools: buildBuiltinRegistry(),
      permissions: PermissionEngine(cwd: root.path, mode: PermissionMode.bypassPermissions),
      sleep: (_) async {},
    ));
    engine = e;
    sub = e.events.listen((ev) {
      transcript.apply(ev);
    });
    await e.start();
  }

  // 预热阶段先跑一次，再进入正式循环
  await newSession();
  var lastRssSampleAt = sw.elapsed;
  final warmupDuration = Duration(milliseconds: (deadline.inMilliseconds * warmupFraction).round());
  int? warmupRssMb;
  int peakRssMb = 0;

  while (sw.elapsed < deadline) {
    await engine!.submit('第 $iterations 轮：读取 data.txt 并总结');
    engineTurns++;
    iterations++;
    // 渲染路径
    final lines = transcript.renderLines(100, Theme.dark);
    for (var r = 0; r < 40 && r < lines.length; r++) {
      screen.put(r, 0, lines[r]);
    }
    renderer.render(screen);
    if (transcript.items.length > 200) transcript.clear();
    if (iterations % rotateEvery == 0) {
      await newSession();
    }
    final now = sw.elapsed;
    if ((now - lastRssSampleAt).inMilliseconds >= sampleMs || now >= deadline) {
      lastRssSampleAt = now;
      final rssMb = (ProcessInfo.currentRss / 1024 / 1024).round();
      rssSamples.add((t: now.inMilliseconds / 1000, rssMb: rssMb));
      if (rssMb > peakRssMb) peakRssMb = rssMb;
      if (warmupRssMb == null && now >= warmupDuration) warmupRssMb = rssMb;
    }
  }
  await sub?.cancel();
  await engine?.dispose();
  sw.stop();

  final finalRss = (ProcessInfo.currentRss / 1024 / 1024).round();
  if (finalRss > peakRssMb) peakRssMb = finalRss;
  warmupRssMb ??= rssSamples.isEmpty ? finalRss : rssSamples.first.rssMb;
  final growth = finalRss - warmupRssMb;
  final firstRss = rssSamples.isEmpty ? finalRss : rssSamples.first.rssMb;

  stdout.writeln('迭代 $iterations 轮（${(iterations / seconds).toStringAsFixed(1)} 轮/秒），引擎回合计 $engineTurns，会话轮换 $sessions 个，耗时 ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)}s');
  stdout.writeln('RSS：初始 ${firstRss}MB -> 预热后 ${warmupRssMb}MB -> 结束 ${finalRss}MB，峰值 ${peakRssMb}MB，预热后增长 ${growth >= 0 ? '+' : ''}${growth}MB');
  if (rssSamples.isNotEmpty) {
    final sb = StringBuffer('RSS 采样(MB)：');
    for (final s in rssSamples.take(12)) {
      sb.write('${s.t.toStringAsFixed(0)}s=${s.rssMb} ');
    }
    if (rssSamples.length > 12) sb.write('… 共 ${rssSamples.length} 个采样');
    stdout.writeln(sb.toString());
  }
  final ok = growth <= maxGrowthMb;
  stdout.writeln(ok ? '结论：通过（预热后 RSS 增长未超过 ${maxGrowthMb.toStringAsFixed(0)}MB 阈值）' : '结论：失败（预热后 RSS 增长 ${growth}MB 超过阈值 ${maxGrowthMb.toStringAsFixed(0)}MB，疑似内存泄漏）');
  try {
    await root.delete(recursive: true);
  } on FileSystemException {
    // Windows 偶发占用，忽略
  }
  exit(ok ? 0 : 1);
}

