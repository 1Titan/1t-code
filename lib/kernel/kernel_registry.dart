import 'package:flutter/material.dart';

import 'agent_kernel.dart';
import 'claude_code/claude_code_kernel.dart';
import 'kernels/one_t_engine_catalog.dart';
import 'kernels/one_t_engine_kernel.dart';
import '../remote/remote_claude.dart';

/// The kernels the user can pick from. Another kernel is an adapter and a
/// line here.
abstract final class KernelRegistry {
  static final KernelDescriptor claudeCode = KernelDescriptor(
    id: 'claude-code',
    label: 'Claude Code',
    icon: Icons.auto_awesome_rounded,
    description: 'Anthropic’s coding agent',
    create: (context) => ClaudeCodeKernel(
      claudeCode,
      context,
      // On the project's host: this machine, or a remote one's.
      start: startClaude,
      readHistory: readClaudeHistory,
      readHistoryPage: readClaudeHistoryPage,
      readHistoryUntil: (session, {required turns, before, required until}) =>
          readClaudeHistoryPage(
            session,
            turns: turns,
            before: before,
            until: until,
          ),
      searchEarlierHistory: searchClaudeEarlierHistory,
      readGoal: readClaudeGoal,
      forkSession: forkClaudeSession,
      usageOffBy: () => claudeUsageOffByAt(context.cwd),
      rejectTooOld: rejectTooOldClaude,
    ),
    catalog: const ClaudeCatalog(),
  );

  /// 1t-code's own Dart agent engine (`packages/one_t_engine`), configured
  /// from `~/.1t-code/settings.json`.
  static final KernelDescriptor oneTEngine = KernelDescriptor(
    id: 'one_t_engine',
    label: '1t-code',
    icon: Icons.terminal_rounded,
    description: '1t-code’s built-in Dart agent engine',
    create: (context) => OneTEngineKernel(oneTEngine, context),
    catalog: const OneTEngineCatalog(),
    isBuiltin: true,
  );

  static List<KernelDescriptor> _all = [claudeCode, oneTEngine];

  static List<KernelDescriptor> get all => _all;

  /// Replaces the kernels on offer, e.g. with mock ones under test.
  static void use(List<KernelDescriptor> kernels) => _all = kernels;
}
