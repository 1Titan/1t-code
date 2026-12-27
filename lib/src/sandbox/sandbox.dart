import 'dart:io';

/// 沙箱探测结果与命令包装能力。
class SandboxInfo {
  final String platform;
  final String mechanism;
  final bool available;
  final String? degradedReason;
  final List<String> Function(List<String> cmd, String cwd) wrap;

  const SandboxInfo({
    required this.platform,
    required this.mechanism,
    required this.available,
    this.degradedReason,
    required this.wrap,
  });

  String get summary => available
      ? '$platform: $mechanism'
      : '$platform: 无可用 OS 沙箱（${degradedReason ?? '未知原因'}），仅审批门控';
}

Future<bool> _onPath(String executable) async {
  try {
    final r = Platform.isWindows
        ? await Process.run('where', [executable], runInShell: true)
        : await Process.run('which', [executable]);
    return r.exitCode == 0 && (r.stdout as String).trim().isNotEmpty;
  } on ProcessException {
    return false;
  } on FileSystemException {
    return false;
  }
}

class Sandbox {
  /// 探测当前平台可用的 OS 级沙箱。失败不抛错，返回降级信息。
  static Future<SandboxInfo> detect() async {
    if (Platform.isMacOS) {
      final ok = await _onPath('sandbox-exec');
      if (ok) {
        return SandboxInfo(
          platform: 'macOS',
          mechanism: 'Seatbelt (sandbox-exec)',
          available: true,
          wrap: (cmd, cwd) {
            final q = cwd.replaceAll('"', r'\"');
            final profile = '(version 1)(allow default)'
                '(deny file-write*)'
                '(allow file-write* (subpath "/tmp") (subpath "/private/tmp") '
                '(subpath "/var/folders") (subpath "$q") (literal "/dev/null"))';
            return ['sandbox-exec', '-p', profile, ...cmd];
          },
        );
      }
      return SandboxInfo(
        platform: 'macOS',
        mechanism: 'none',
        available: false,
        degradedReason: 'sandbox-exec 不可用',
        wrap: (cmd, _) => cmd,
      );
    }
    if (Platform.isLinux) {
      if (await _onPath('bwrap')) {
        // 验证 bwrap 可以实际运行（无用户命名空间权限时会失败）
        try {
          final r = await Process.run('bwrap', ['--ro-bind', '/', '/', 'true']);
          if (r.exitCode == 0) {
            return SandboxInfo(
              platform: 'Linux',
              mechanism: 'bubblewrap',
              available: true,
              wrap: (cmd, cwd) => [
                    'bwrap',
                    '--ro-bind', '/', '/',
                    '--bind', cwd, cwd,
                    '--dev', '/dev',
                    '--proc', '/proc',
                    '--tmpfs', '/tmp',
                    '--chdir', cwd,
                    ...cmd,
                  ],
            );
          }
        } on ProcessException {
          // fallthrough
        }
      }
      return SandboxInfo(
        platform: 'Linux',
        mechanism: 'none',
        available: false,
        degradedReason: 'bwrap 不可用或无用户命名空间权限',
        wrap: (cmd, _) => cmd,
      );
    }
    if (Platform.isWindows) {
      return SandboxInfo(
        platform: 'Windows',
        mechanism: 'none',
        available: false,
        degradedReason: '首版未接入受限令牌沙箱，建议配合 WSL2',
        wrap: (cmd, _) => cmd,
      );
    }
    return SandboxInfo(
      platform: Platform.operatingSystem,
      mechanism: 'none',
      available: false,
      degradedReason: '未知平台',
      wrap: (cmd, _) => cmd,
    );
  }
}
