import 'dart:io';

import 'package:one_t_code/one_t_code.dart';

/// 发布打包脚本：`dart run tool/package/release.dart --version 0.2.0 --out dist [--base-url URL] [--notes "..."] [--binary platform=path]...`
/// 默认收集 build/1t.exe（windows-x64）以及 build/<platform>/1t（如果存在）。
Future<void> main(List<String> argv) async {
  String version = appVersion;
  String out = 'dist';
  String baseUrl = 'https://github.com/1Titan/1t-code/releases/download';
  String notes = '';
  final binaries = <String, File>{};
  for (var i = 0; i < argv.length; i++) {
    String next() => i + 1 < argv.length ? argv[++i] : '';
    switch (argv[i]) {
      case '--version':
        version = next();
      case '--out':
        out = next();
      case '--base-url':
        baseUrl = next();
      case '--notes':
        notes = next();
      case '--binary':
        final kv = next();
        final eq = kv.indexOf('=');
        if (eq <= 0) {
          stderr.writeln('--binary 需要 platform=path 形式');
          exit(64);
        }
        binaries[kv.substring(0, eq)] = File(kv.substring(eq + 1));
      default:
        stderr.writeln('未知参数：${argv[i]}');
        exit(64);
    }
  }
  if (binaries.isEmpty) {
    final win = File('build/1t.exe');
    if (win.existsSync()) binaries['windows-x64'] = win;
    final linux = File('build/linux-x64/1t');
    if (linux.existsSync()) binaries['linux-x64'] = linux;
    final mac = File('build/macos-arm64/1t');
    if (mac.existsSync()) binaries['macos-arm64'] = mac;
  }
  if (binaries.isEmpty) {
    stderr.writeln('未找到可发布的二进制：先运行 dart compile exe bin/1t.dart -o build/1t.exe，或用 --binary 指定');
    exit(1);
  }
  try {
    final result = await buildRelease(
      version: version,
      outDir: Directory(out),
      binaries: binaries,
      baseUrl: baseUrl,
      notes: notes,
    );
    stdout.writeln('已生成发布产物（版本 ${result.version}，目录 ${result.outDir.path}）：');
    for (final a in result.artifacts) {
      stdout.writeln('  ${a.fileName.padRight(24)} ${(a.size / 1024 / 1024).toStringAsFixed(2)}MB  sha256=${a.sha256.substring(0, 16)}…');
    }
    for (final f in result.generatedFiles) {
      stdout.writeln('  + $f');
    }
    stdout.writeln('\n发布步骤：1) 上传二进制与 .sha256 到 ${baseUrl}/v${result.version}/；2) 把 manifest.json 放到 updateUrl；3) 把 homebrew/1t.rb 提交到 tap、scoop/1t.json 提交到 bucket、winget/ 提交 PR。');
  } on HarnessError catch (e) {
    stderr.writeln('打包失败：${e.userMessage()}');
    exit(1);
  }
}
