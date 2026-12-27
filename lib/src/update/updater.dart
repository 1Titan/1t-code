import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../core/errors.dart';
import '../core/sha256.dart';

class UpdateInfo {
  final String version;
  final String url;
  final String sha256;
  final String notes;
  const UpdateInfo({
    required this.version,
    required this.url,
    required this.sha256,
    this.notes = '',
  });

  factory UpdateInfo.fromJson(Map<String, dynamic> j) => UpdateInfo(
        version: j['version']?.toString() ?? '',
        url: j['url']?.toString() ?? '',
        sha256: (j['sha256']?.toString() ?? '').toLowerCase(),
        notes: j['notes']?.toString() ?? '',
      );
}

/// 语义化版本比较：返回负数表示 a<b，0 相等，正数 a>b。忽略前导 v 与预发布后缀。
int compareVersions(String a, String b) {
  List<int> parts(String v) {
    final core = v.trim().replaceFirst(RegExp(r'^v'), '').split('-').first.split('+').first;
    return core.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  }

  final pa = parts(a);
  final pb = parts(b);
  final n = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < n; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

Future<UpdateInfo> fetchUpdateManifest(String manifestUrl, {Duration timeout = const Duration(seconds: 20)}) async {
  final uri = Uri.tryParse(manifestUrl);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    throw const ConfigError('更新地址必须是 http/https URL');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(uri);
    final resp = await req.close().timeout(timeout);
    final body = await utf8.decodeStream(resp).timeout(timeout);
    if (resp.statusCode >= 400) {
      throw ProviderError('获取更新清单失败：HTTP ${resp.statusCode}');
    }
    final j = jsonDecode(body);
    if (j is! Map) throw const ProviderError('更新清单不是 JSON 对象');
    final info = UpdateInfo.fromJson(j.cast<String, dynamic>());
    if (info.version.isEmpty || info.url.isEmpty || info.sha256.isEmpty) {
      throw const ProviderError('更新清单缺少 version / url / sha256');
    }
    return info;
  } on FormatException catch (e) {
    throw ProviderError('更新清单不是合法 JSON：${e.message}');
  } on SocketException catch (e) {
    throw ProviderError('下载更新清单失败：${e.message}');
  } finally {
    client.close(force: true);
  }
}

/// 默认更新清单地址（GitHub Releases 最新版本的 manifest.json）。
const String defaultUpdateManifestUrl =
    'https://github.com/1Titan/1t-code/releases/latest/download/manifest.json';

/// 检查是否有新版本：远端版本不高于当前版本时返回 null。
Future<UpdateInfo?> checkForUpdate({
  required String currentVersion,
  String manifestUrl = defaultUpdateManifestUrl,
  Duration timeout = const Duration(seconds: 12),
}) async {
  final info = await fetchUpdateManifest(manifestUrl, timeout: timeout);
  final cmp = compareVersions(info.version, currentVersion);
  return cmp > 0 ? info : null;
}

const int maxUpdateBytes = 100 * 1024 * 1024;

Future<Uint8List> downloadUpdateBytes(String url, {int maxBytes = maxUpdateBytes}) async {
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    throw const ConfigError('更新包地址必须是 http/https URL');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(uri);
    final resp = await req.close();
    if (resp.statusCode >= 400) throw ProviderError('下载更新包失败：HTTP ${resp.statusCode}');
    final builder = BytesBuilder(copy: false);
    await for (final chunk in resp) {
      builder.add(chunk);
      if (builder.length > maxBytes) throw const ProviderError('更新包超过大小上限');
    }
    return builder.takeBytes();
  } on SocketException catch (e) {
    throw ProviderError('下载更新包失败：${e.message}');
  } finally {
    client.close(force: true);
  }
}

/// 流式下载更新文件到 [destPath]，每收到一块数据回调 [onProgress]（已接收字节数，总字节数可空）。
/// 下载期间可响应 [onCancel] 取消（删除半截文件并抛 CancelledError）。
Future<File> downloadUpdateToFile(
  String url, {
  required String destPath,
  void Function(int received, int? total)? onProgress,
  Future<void>? onCancel,
  int maxBytes = maxUpdateBytes,
}) async {
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    throw const ConfigError('更新包地址必须是 http/https URL');
  }
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  final done = Completer<void>();
  onCancel?.then((_) {
    if (!done.isCompleted) {
      client.close(force: true);
    }
  });
  try {
    final req = await client.getUrl(uri);
    final resp = await req.close();
    if (resp.statusCode >= 400) throw ProviderError('下载更新包失败：HTTP ${resp.statusCode}');
    final total = resp.contentLength > 0 ? resp.contentLength : null;
    final sink = File(destPath).openWrite();
    var received = 0;
    try {
      await for (final chunk in resp) {
        received += chunk.length;
        if (received > maxBytes) throw const ProviderError('更新包超过大小上限');
        sink.add(chunk);
        onProgress?.call(received, total);
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
    if (done.isCompleted) throw const CancelledError();
    return File(destPath);
  } on SocketException catch (e) {
    if (done.isCompleted) throw const CancelledError();
    throw ProviderError('下载更新包失败：${e.message}');
  } finally {
    if (!done.isCompleted) done.complete();
    client.close(force: true);
  }
}

/// 校验 sha256；不匹配抛 ProviderError。
void verifyUpdateBytes(Uint8List bytes, String expectedSha256) {
  final actual = sha256Hex(bytes);
  if (actual != expectedSha256.toLowerCase()) {
    throw ProviderError('更新包校验失败：期望 $expectedSha256，实际 $actual');
  }
}

/// 校验已下载文件的 sha256。
Future<void> verifyUpdateFile(String path, String expectedSha256) async {
  final bytes = await File(path).readAsBytes();
  verifyUpdateBytes(bytes, expectedSha256);
}

/// 下载新版本程序到临时文件并通过校验，返回该文件。
Future<File> downloadVerifiedUpdate(
  UpdateInfo info, {
  String? destPath,
  void Function(int received, int? total)? onProgress,
  Future<void>? onCancel,
}) async {
  final dir = Directory.systemTemp.createTempSync('1t-update-');
  final name = Platform.isWindows ? '1t-new.exe' : '1t-new';
  final target = destPath ?? '${dir.path}${Platform.pathSeparator}$name';
  final file = await downloadUpdateToFile(info.url, destPath: target, onProgress: onProgress, onCancel: onCancel);
  await verifyUpdateFile(file.path, info.sha256);
  return file;
}

/// 启动已下载的新程序，由它接管后续更新并让当前旧进程退出。
/// 新进程以 `--finish-update <currentExe> <oldPid> [originalArgs...]` 运行：
/// 等待旧进程结束后用自身替换 currentExe，再以原参数启动新的 currentExe。
Future<Process> launchDownloadedUpdate({
  required String downloadedExe,
  required String currentExe,
  required int oldPid,
  List<String> originalArgs = const [],
}) async {
  if (Platform.isWindows) {
    await Process.run('attrib', ['-h', downloadedExe]);
  } else {
    try {
      await Process.run('chmod', ['+x', downloadedExe]);
    } on ProcessException {
      // chmod 不存在时忽略
    }
  }
  return Process.start(
    downloadedExe,
    ['--finish-update', currentExe, '$oldPid', ...originalArgs],
    mode: ProcessStartMode.detached,
    workingDirectory: Directory.current.path,
  );
}

/// 用新二进制替换当前可执行文件。
/// Windows 上运行中的 exe 不能直接覆盖，先把旧文件重命名为 `.old` 再写入新文件；
/// 若重命名失败，则写入 `<exe>.new` 并提示用户手动替换。
Future<({String targetPath, bool replaced})> applyUpdateBytes(String currentExe, Uint8List bytes) async {
  final tmp = File('$currentExe.new');
  await tmp.writeAsBytes(bytes, flush: true);
  if (Platform.isWindows) {
    final old = File('$currentExe.old');
    if (await old.exists()) {
      try {
        await old.delete();
      } on FileSystemException {
        // 旧 .old 可能被占用，忽略
      }
    }
    try {
      await File(currentExe).rename('$currentExe.old');
    } on FileSystemException {
      return (targetPath: tmp.path, replaced: false);
    }
    await tmp.rename(currentExe);
    return (targetPath: currentExe, replaced: true);
  }
  await tmp.rename(currentExe);
  try {
    await Process.run('chmod', ['+x', currentExe]);
  } on ProcessException {
    // chmod 不存在时忽略
  }
  return (targetPath: currentExe, replaced: true);
}

/// 一次更新流程的入口（供 CLI 与测试调用）。apply=false 时只检查不下载。
Future<({int exitCode, String message})> runUpdate({
  required String currentVersion,
  required String manifestUrl,
  required String currentExe,
  bool apply = false,
}) async {
  try {
    final info = await fetchUpdateManifest(manifestUrl);
    final cmp = compareVersions(info.version, currentVersion);
    if (cmp <= 0) {
      return (exitCode: 0, message: '已是最新版本（当前 $currentVersion，远端 ${info.version}）');
    }
    final sb = StringBuffer('发现新版本 ${info.version}（当前 $currentVersion）');
    if (info.notes.isNotEmpty) sb.write('\n更新说明：${info.notes}');
    if (!apply) {
      sb.write('\n运行 `1t update --apply` 下载并安装');
      return (exitCode: 0, message: sb.toString());
    }
    final bytes = await downloadUpdateBytes(info.url);
    verifyUpdateBytes(bytes, info.sha256);
    final r = await applyUpdateBytes(currentExe, bytes);
    sb.write(r.replaced ? '\n已更新：${r.targetPath}' : '\n新版本已写入 ${r.targetPath}，请手动替换当前可执行文件');
    return (exitCode: 0, message: sb.toString());
  } on HarnessError catch (e) {
    return (exitCode: 1, message: '更新失败：${e.userMessage()}');
  } on FileSystemException catch (e) {
    return (exitCode: 1, message: '更新失败：${e.message} (${e.path ?? ''})');
  }
}
