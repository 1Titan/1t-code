import 'dart:io';
import 'dart:math';

import '../context/context.dart' show dataHome;

class WorktreeInfo {
  final String repoRoot;
  final String path;
  final String branch;
  final String baseCommit;
  const WorktreeInfo({
    required this.repoRoot,
    required this.path,
    required this.branch,
    required this.baseCommit,
  });

  String get summary => 'worktree: $path（分支 $branch，基线 ${baseCommit.length > 8 ? baseCommit.substring(0, 8) : baseCommit}）';
}

Future<ProcessResult> _git(List<String> args, String cwd) =>
    Process.run('git', args, workingDirectory: cwd, runInShell: false).timeout(const Duration(seconds: 30));

/// 在独立 git worktree 中工作：基于 HEAD 新建分支与临时目录。非 git 仓库返回 null。
Future<WorktreeInfo?> createWorktree(String cwd, {String? worktreesRoot}) async {
  try {
    final top = await _git(['rev-parse', '--show-toplevel'], cwd);
    if (top.exitCode != 0) return null;
    final repoRoot = (top.stdout as String).trim();
    final head = await _git(['rev-parse', 'HEAD'], repoRoot);
    if (head.exitCode != 0) return null;
    final base = (head.stdout as String).trim();
    final id = '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}-${Random().nextInt(0xffff).toRadixString(16).padLeft(4, '0')}';
    final branch = '1t/wt-$id';
    final root = worktreesRoot ?? '$dataHome${Platform.pathSeparator}worktrees';
    final path = '$root${Platform.pathSeparator}$id';
    await Directory(root).create(recursive: true);
    final add = await _git(['worktree', 'add', '-b', branch, path, base], repoRoot);
    if (add.exitCode != 0) return null;
    return WorktreeInfo(repoRoot: repoRoot, path: path, branch: branch, baseCommit: base);
  } on ProcessException {
    return null; // 没有 git
  } on FileSystemException {
    return null;
  } on Object {
    return null;
  }
}

/// worktree 是否有未提交修改或新提交。
Future<bool> worktreeHasChanges(WorktreeInfo info) async {
  try {
    final status = await _git(['status', '--porcelain'], info.path);
    if (status.exitCode == 0 && (status.stdout as String).trim().isNotEmpty) return true;
    final count = await _git(['rev-list', '--count', '${info.baseCommit}..HEAD'], info.path);
    if (count.exitCode == 0) {
      final n = int.tryParse((count.stdout as String).trim());
      if (n != null && n > 0) return true;
    }
  } on Object {
    // 忽略
  }
  return false;
}

/// 清理 worktree；未变更（unchanged）时连同分支一起删除，否则保留供用户查看。
Future<bool> cleanupWorktree(WorktreeInfo info, {required bool hasChanges}) async {
  try {
    if (!hasChanges) {
      await _git(['worktree', 'remove', '--force', info.path], info.repoRoot);
      await _git(['branch', '-D', info.branch], info.repoRoot);
      return true;
    }
  } on Object {
    // 忽略
  }
  return false;
}
