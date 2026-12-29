// Work mode (工作模式 · PPT-first) helpers shared by the session and composer.
//
// The mode id and the prompt notes live in `work_prompt.dart` (pure Dart);
// this file re-exports them and adds the option/ordering helpers the chat
// layer uses to offer work mode next to the built-in modes and to cycle
// between programming mode (`agent`) and work mode (`work`) with Shift+Tab.

import 'package:flutter/material.dart';

import '../kernel/kernel_types.dart';
import 'work_prompt.dart';

export 'work_prompt.dart'
    show
        kWorkModeId,
        workModeEntryNote,
        workModeExitNote,
        workModeReminder,
        workModeToolsHint,
        workModeTurnNote;

/// The option used for work mode when a kernel's mode list does not include
/// it (older kernels and plugins that only know `agent`/`ask`/`plan`).
///
/// The composer replaces its label and description with the localized
/// `workModeName` / `workModeDescription` strings for display.
const KernelOption kDefaultWorkModeOption = KernelOption(
  kWorkModeId,
  'Work',
  Icons.work_outline,
  'Work on slides and documents (PPT-first)',
);

/// Whether [options] already offers work mode natively.
bool hasNativeWorkMode(List<KernelOption> options) =>
    options.any((option) => option.id == kWorkModeId);

/// [options] without work mode: the composer no longer offers work mode in
/// its mode picker (the sidebar toggle switches the work surface instead,
/// whether the kernel lists `work` or not).
List<KernelOption> withoutWorkModeOption(List<KernelOption> options) => [
  for (final option in options)
    if (option.id != kWorkModeId) option,
];

/// [options] with work mode present, placed right after programming mode
/// (`agent`), so Shift+Tab moves straight from programming to work mode:
/// `agent → work → ask → plan`.
///
/// A kernel-provided work option is kept as is; otherwise
/// [kDefaultWorkModeOption] is appended, to be handled by the session's
/// local overlay without sending it to the kernel.
List<KernelOption> withWorkModeOption(List<KernelOption> options) {
  final work =
      options.where((option) => option.id == kWorkModeId).firstOrNull ??
      kDefaultWorkModeOption;
  final others = [
    for (final option in options)
      if (option.id != kWorkModeId) option,
  ];
  final agentAt = others.indexWhere((option) => option.id == 'agent');
  final at = agentAt >= 0 ? agentAt + 1 : 0;
  return [...others.take(at), work, ...others.skip(at)];
}
