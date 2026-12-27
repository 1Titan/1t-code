import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:one_t_code/one_t_code.dart';

const String _version = appVersion;
const String _downloadBase =
    'https://github.com/1Titan/1t-code/releases/latest/download';

String _binaryFileName() => Platform.isWindows ? '1t.exe' : '1t';

String _releaseAssetName() {
  if (Platform.isWindows) return '1t-windows-x64.exe';
  if (Platform.isMacOS) return Platform.version.contains('arm64') ? '1t-macos-arm64' : '1t-macos-x64';
  return Platform.version.contains('arm64') ? '1t-linux-arm64' : '1t-linux-x64';
}

Future<void> main(List<String> argv) async {
  String? localPath;
  var modifyPath = true;
  var quiet = false;
  for (var i = 0; i < argv.length; i++) {
    switch (argv[i]) {
      case '--local':
        localPath = i + 1 < argv.length ? argv[++i] : null;
      case '--no-path':
        modifyPath = false;
      case '--quiet':
        quiet = true;
      case '--version':
      case '-V':
        stdout.writeln('1t-setup $_version');
        return;
      case '--help':
      case '-h':
        stdout.writeln('''
1t-code 安装程序 $_version

用法：
  1t-setup                     下载最新版本并安装到 ~/.local/bin（加入 PATH）
  1t-setup --local <1t.exe>    使用本地已有的 1t.exe 安装
选项：
  --no-path                    不修改 PATH 环境变量
  --quiet                      精简输出

安装目录：${_installDir().path}
安装完成后在新终端或当前项目直接运行 `1t` 即可使用。
''');
        return;
      default:
        stderr.writeln('未知参数：${argv[i]}（使用 --help 查看用法）');
        exit(64);
    }
  }

  void say(String msg) {
    if (!quiet) stdout.writeln(msg);
  }

  final target = File('${_installDir().path}${Platform.pathSeparator}${_binaryFileName()}');
  try {
    await _install(localPath: localPath, target: target, say: say);
  } on Object catch (e) {
    stderr.writeln('安装失败：${asHarnessError(e).userMessage()}');
    exit(1);
  }

  if (modifyPath) {
    final changed = await _ensureOnPath(target.parent.path, say: say);
    if (!changed && !quiet) say('PATH 中已包含 ${target.parent.path}');
  }

  say('');
  say('安装完成：${target.path}');
  if (!quiet) {
    say('请新开一个终端（或在当前终端重新加载 PATH），然后在任意项目中运行：1t');
    say('首次运行会进入配置向导：1t doctor 可做环境自检。');
  }
}

Directory _homeDir() {
  final override = Platform.environment['ONE_T_INSTALL_HOME'];
  if (override != null && override.trim().isNotEmpty) return Directory(override.trim());
  final home = Platform.isWindows
      ? (Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'] ?? '.')
      : (Platform.environment['HOME'] ?? '.');
  return Directory(home);
}

/// 安装目标目录：`~/.local/bin`。
Directory _installDir() => Directory('${_homeDir().path}${Platform.pathSeparator}.local${Platform.pathSeparator}bin');

Future<void> _install({
  required String? localPath,
  required File target,
  required void Function(String) say,
}) async {
  final tmpDir = await Directory.systemTemp.createTemp('1t-setup-');
  try {
    File source;
    if (localPath != null && localPath.trim().isNotEmpty) {
      source = File(localPath.trim());
      if (!await source.exists()) throw ConfigError('指定的本地文件不存在：${localPath.trim()}');
      say('使用本地安装包：${source.path}');
    } else {
      final beside = _findBesideInstaller();
      if (beside != null) {
        source = beside;
        say('使用安装包同目录的 1t 程序：${source.path}');
      } else {
        final url = '$_downloadBase/${_releaseAssetName()}';
        say('正在下载 1t-code $_version …');
        final dest = '${tmpDir.path}${Platform.pathSeparator}${_binaryFileName()}';
        var lastShown = -1;
        final downloaded = await downloadUpdateToFile(url, destPath: dest, onProgress: (received, total) {
          final pct = (total != null && total > 0) ? (received * 100 ~/ total) : -1;
          if (pct != lastShown) {
            lastShown = pct;
            final size = formatBytes(received);
            stdout.write('\r  已下载 $size${pct >= 0 ? '（$pct%）' : ''}   ');
          }
        });
        stdout.writeln();
        source = downloaded;
        await _verifyDownloaded(source, say);
      }
    }
    await target.parent.create(recursive: true);
    await _replaceFile(source, target);
    if (!Platform.isWindows) {
      try {
        await Process.run('chmod', ['+x', target.path]);
      } on ProcessException {
        // 非 POSIX 环境忽略
      }
    }
    say('已复制到 ${target.path}');
  } finally {
    try {
      await tmpDir.delete(recursive: true);
    } on FileSystemException {
      // 临时目录清理失败忽略
    }
  }
}

File? _findBesideInstaller() {
  try {
    final dir = File(Platform.resolvedExecutable).parent;
    for (final name in [_binaryFileName(), _releaseAssetName()]) {
      final f = File('${dir.path}${Platform.pathSeparator}$name');
      if (f.path == Platform.resolvedExecutable) continue;
      if (f.existsSync()) return f;
    }
  } on Object {
    // 忽略
  }
  return null;
}

Future<void> _verifyDownloaded(File file, void Function(String) say) async {
  final digest = sha256Hex(await file.readAsBytes());
  final shaUrl = '$_downloadBase/${_releaseAssetName()}.sha256';
  try {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final resp = await (await client.getUrl(Uri.parse(shaUrl))).close();
      final text = await utf8.decodeStream(resp);
      if (resp.statusCode == 200) {
        final expected = text.trim().split(RegExp(r'\s+')).first.toLowerCase();
        if (expected.isNotEmpty && expected != digest) {
          throw ProviderError('SHA-256 校验失败：期望 $expected，实际 $digest');
        }
        say('SHA-256 校验通过');
        return;
      }
    } finally {
      client.close(force: true);
    }
  } on Object catch (e) {
    if (e is ProviderError && e.message.startsWith('SHA-256')) rethrow;
    // 缺少 .sha256 文件时跳过校验
  }
}

Future<void> _replaceFile(File source, File target) async {
  if (source.absolute.path == target.absolute.path) return;
  final tmp = File('${target.path}.installing');
  await source.copy(tmp.path);
  try {
    if (await target.exists()) await target.delete();
  } on FileSystemException {
    throw PlatformError('无法覆盖 ${target.path}：请先关闭正在运行的 1t 后重试');
  }
  await tmp.rename(target.path);
}

Future<bool> _ensureOnPath(String dir, {required void Function(String) say}) async {
  if (Platform.isWindows) {
    final script = r'''
$dir = $env:ONE_T_SETUP_DIR
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($null -eq $userPath) { $userPath = "" }
$parts = $userPath -split ';' | Where-Object { $_ -ne "" }
if ($parts | Where-Object { $_.TrimEnd('\') -ieq $dir.TrimEnd('\') }) { exit 0 }
$newPath = ($parts + $dir) -join ';'
[Environment]::SetEnvironmentVariable("Path", $newPath, "User")
exit 1
''';
    final r = await Process.run(
      'powershell',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', script],
      environment: {...Platform.environment, 'ONE_T_SETUP_DIR': dir},
      runInShell: false,
    );
    if (r.exitCode == 0) return false;
    if (r.exitCode == 1) {
      // 同时更新当前进程 PATH，方便同一终端里的子进程立即使用
      final cur = Platform.environment['PATH'] ?? '';
      final sep = Platform.isWindows ? ';' : ':';
      if (!cur.toLowerCase().contains(dir.toLowerCase())) {
        Platform.environment['PATH'] = cur.isEmpty ? dir : '$cur$sep$dir';
      }
      say('已把 $dir 加入用户 PATH（新开终端生效）');
      return true;
    }
    stderr.writeln('修改 PATH 失败：${r.stderr}');
    return false;
  }
  final shellRc = File('${_homeDir().path}/.bashrc');
  const line = 'export PATH="\$HOME/.local/bin:\$PATH"';
  try {
    final existing = await shellRc.exists() ? await shellRc.readAsString() : '';
    if (existing.contains('.local/bin')) return false;
    await shellRc.writeAsString('${existing.isEmpty || existing.endsWith('\n') ? existing : '$existing\n'}$line\n', mode: FileMode.append);
    say('已把 ~/.local/bin 写入 ~/.bashrc（新开终端生效）');
    return true;
  } on FileSystemException catch (e) {
    stderr.writeln('修改 ~/.bashrc 失败：${e.message}');
    return false;
  }
}
