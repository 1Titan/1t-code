import 'dart:convert';
import 'dart:io';

import '../core/errors.dart';
import '../core/sha256.dart';

/// 单个平台产物的发布信息。
class ReleaseArtifact {
  final String platform; // 如 windows-x64 / macos-arm64 / linux-x64
  final String fileName;
  final int size;
  final String sha256;
  final String url;
  const ReleaseArtifact({
    required this.platform,
    required this.fileName,
    required this.size,
    required this.sha256,
    required this.url,
  });

  Map<String, dynamic> toJson() =>
      {'platform': platform, 'file': fileName, 'size': size, 'sha256': sha256, 'url': url};
}

/// 发布产物的生成结果。
class ReleaseResult {
  final String version;
  final Directory outDir;
  final List<ReleaseArtifact> artifacts;
  final List<String> generatedFiles;
  const ReleaseResult({
    required this.version,
    required this.outDir,
    required this.artifacts,
    required this.generatedFiles,
  });
}

String _artifactFileName(String platform) => platform.startsWith('windows') ? '1t-$platform.exe' : '1t-$platform';

/// 为某个平台生成 Homebrew formula（含 macOS/Linux 的 arm64 与 x64 四个 on_* 分支）。
String buildHomebrewFormula({
  required String version,
  required Map<String, ReleaseArtifact> byPlatform,
  String desc = 'TUI-first coding agent harness written in Dart',
  String homepage = 'https://github.com/1Titan/1t-code',
}) {
  String block(String platform, String indent) {
    final a = byPlatform[platform];
    if (a == null) return '';
    return '${indent}url "${a.url}"\n${indent}sha256 "${a.sha256}"\n';
  }

  final sb = StringBuffer()
    ..writeln('class OneTCode < Formula')
    ..writeln('  desc "$desc"')
    ..writeln('  homepage "$homepage"')
    ..writeln('  version "$version"')
    ..writeln('  license "1Titan Open Source License 1.0"')
    ..writeln();
  final mac = '${block('macos-arm64', '    ')}${block('macos-x64', '    ')}';
  if (mac.isNotEmpty) {
    sb
      ..writeln('  on_macos do')
      ..writeln('    on_arm do')
      ..write(block('macos-arm64', '      '))
      ..writeln('    end')
      ..writeln('    on_intel do')
      ..write(block('macos-x64', '      '))
      ..writeln('    end')
      ..writeln('  end');
  }
  final linux = '${block('linux-arm64', '    ')}${block('linux-x64', '    ')}';
  if (linux.isNotEmpty) {
    sb
      ..writeln('  on_linux do')
      ..writeln('    on_arm do')
      ..write(block('linux-arm64', '      '))
      ..writeln('    end')
      ..writeln('    on_intel do')
      ..write(block('linux-x64', '      '))
      ..writeln('    end')
      ..writeln('  end');
  }
  sb
    ..writeln()
    ..writeln('  def install')
    ..writeln('    bin.install "1t-#{OS.mac? ? "macos" : "linux"}-#{Hardware::CPU.arm? ? "arm64" : "x64"}"')
    ..writeln('  end')
    ..writeln('end');
  return sb.toString();
}

/// Scoop manifest（Windows）。
String buildScoopManifest({
  required String version,
  required ReleaseArtifact? windowsX64,
  String desc = 'TUI-first coding agent harness written in Dart',
  String homepage = 'https://github.com/1Titan/1t-code',
}) {
  final arch = <String, dynamic>{};
  if (windowsX64 != null) {
    arch['64bit'] = {'url': windowsX64.url, 'hash': windowsX64.sha256};
  }
  return '${const JsonEncoder.withIndent('  ').convert({
        'version': version,
        'description': desc,
        'homepage': homepage,
        'license': '1Titan Open Source License 1.0',
        'architecture': arch,
        'bin': '1t.exe',
        'checkver': {'url': '$homepage/releases/latest', 'regex': r'v([\d.]+)'},
        'autoupdate': {
          'architecture': {
            '64bit': {'url': '$homepage/releases/download/v\$version/1t-windows-x64.exe'}
          }
        }
      })}\n';
}

/// winget 多文件清单（version / installer / locale 三份 YAML）。
Map<String, String> buildWingetManifests({
  required String version,
  required ReleaseArtifact? windowsX64,
  String packageId = 'BaoCode.1tCode',
  String publisher = 'BaoCode',
  String packageName = '1t-code',
}) {
  final versionYaml = '''
# yaml-language-server: \$schema=https://aka.ms/winget-manifest.version.1.6.0.schema.json
PackageIdentifier: $packageId
PackageVersion: $version
DefaultLocale: en-US
ManifestType: version
ManifestVersion: 1.6.0
''';
  final installerYaml = '''
# yaml-language-server: \$schema=https://aka.ms/winget-manifest.installer.1.6.0.schema.json
PackageIdentifier: $packageId
PackageVersion: $version
InstallerType: portable
Commands:
  - 1t
Installers:
  - Architecture: x64
    InstallerUrl: ${windowsX64?.url ?? ''}
    InstallerSha256: ${(windowsX64?.sha256 ?? '').toUpperCase()}
    PortableCommandAlias: 1t
ManifestType: installer
ManifestVersion: 1.6.0
''';
  final localeYaml = '''
# yaml-language-server: \$schema=https://aka.ms/winget-manifest.defaultLocale.1.6.0.schema.json
PackageIdentifier: $packageId
PackageVersion: $version
PackageLocale: en-US
Publisher: $publisher
PackageName: $packageName
License: 1Titan Open Source License 1.0
ShortDescription: TUI-first coding agent harness written in Dart
ManifestType: defaultLocale
ManifestVersion: 1.6.0
''';
  return {
    '$packageId.yaml': versionYaml,
    '$packageId.installer.yaml': installerYaml,
    '$packageId.locale.en-US.yaml': localeYaml,
  };
}

/// 生成发布目录：二进制副本 + `.sha256` + `manifest.json`（供 `1t update` 使用）+ 包管理清单。
Future<ReleaseResult> buildRelease({
  required String version,
  required Directory outDir,
  required Map<String, File> binaries,
  String baseUrl = 'https://github.com/1Titan/1t-code/releases/download',
  String notes = '',
}) async {
  if (version.trim().isEmpty) throw const ConfigError('发布版本号不能为空');
  if (!RegExp(r'^\d+\.\d+\.\d+').hasMatch(version)) {
    throw ConfigError('版本号需为语义化版本（如 0.1.0）：$version');
  }
  if (binaries.isEmpty) throw const ConfigError('至少需要一个平台二进制文件');
  final tag = 'v$version';
  await outDir.create(recursive: true);
  final generated = <String>[];
  final artifacts = <ReleaseArtifact>[];

  for (final entry in binaries.entries) {
    final src = entry.value;
    if (!await src.exists()) throw ConfigError('二进制不存在：${src.path}');
    final bytes = await src.readAsBytes();
    final fileName = _artifactFileName(entry.key);
    final dest = File('${outDir.path}${Platform.pathSeparator}$fileName');
    await dest.writeAsBytes(bytes, flush: true);
    final hash = sha256Hex(bytes);
    final shaFile = File('${dest.path}.sha256');
    await shaFile.writeAsString('$hash  $fileName\n');
    generated.add(dest.path);
    generated.add(shaFile.path);
    artifacts.add(ReleaseArtifact(
      platform: entry.key,
      fileName: fileName,
      size: bytes.length,
      sha256: hash,
      url: '${baseUrl.replaceAll(RegExp(r'/$'), '')}/$tag/$fileName',
    ));
  }
  final byPlatform = {for (final a in artifacts) a.platform: a};

  // 更新清单：顶层 url/sha256 指向当前主机平台，files 包含全部平台
  final hostPlatform = artifacts.where((a) => a.platform.startsWith(Platform.operatingSystem)).firstOrNull ?? artifacts.first;
  final manifest = <String, dynamic>{
    'version': version,
    'notes': notes,
    'url': hostPlatform.url,
    'sha256': hostPlatform.sha256,
    'files': {for (final a in artifacts) a.platform: a.toJson()},
  };
  final manifestFile = File('${outDir.path}${Platform.pathSeparator}manifest.json');
  await manifestFile.writeAsString(const JsonEncoder.withIndent('  ').convert(manifest));
  generated.add(manifestFile.path);

  // 包管理清单
  final brewFile = File('${outDir.path}${Platform.pathSeparator}homebrew${Platform.pathSeparator}1t.rb');
  await brewFile.parent.create(recursive: true);
  await brewFile.writeAsString(buildHomebrewFormula(version: version, byPlatform: byPlatform));
  generated.add(brewFile.path);

  final scoopFile = File('${outDir.path}${Platform.pathSeparator}scoop${Platform.pathSeparator}1t.json');
  await scoopFile.parent.create(recursive: true);
  await scoopFile.writeAsString(buildScoopManifest(version: version, windowsX64: byPlatform['windows-x64']));
  generated.add(scoopFile.path);

  final wingetDir = Directory('${outDir.path}${Platform.pathSeparator}winget');
  await wingetDir.create(recursive: true);
  final winget = buildWingetManifests(version: version, windowsX64: byPlatform['windows-x64']);
  for (final e in winget.entries) {
    final f = File('${wingetDir.path}${Platform.pathSeparator}${e.key}');
    await f.writeAsString(e.value);
    generated.add(f.path);
  }

  return ReleaseResult(version: version, outDir: outDir, artifacts: artifacts, generatedFiles: generated);
}
