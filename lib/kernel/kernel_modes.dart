import 'package:flutter/material.dart';

import 'agent_kernel.dart';
import 'kernel_types.dart';

/// Legacy session id written by the removed Work mode. Kept only so old
/// persisted sessions and settings fall back safely to Agent.
const String kLegacyWorkModeId = 'work';
const String kAgentModeId = 'agent';

bool isLegacyWorkModeId(String? id) => id == kLegacyWorkModeId;

const KernelOption kAgentModeOption = KernelOption(
  kAgentModeId,
  'Agent',
  Icons.all_inclusive_rounded,
  'Program as usual',
);

/// Keeps stale legacy Work mode selections out of kernel and plugin
/// requests, falling back to Agent.
class KernelModeChoice extends LocalChoice {
  KernelModeChoice(super.options, {super.selected, super.onChanged});

  // Plugins can replace the mode list independently of the selected id.
  @override
  set options(List<KernelOption> options) {
    super.options = [
      for (final option in options)
        if (!isLegacyWorkModeId(option.id)) option,
    ];
  }

  @override
  String? get selected {
    final id = super.selected;
    if (!isLegacyWorkModeId(id)) return id;
    return options.any((option) => option.id == kAgentModeId)
        ? kAgentModeId
        : options.firstOrNull?.id;
  }

  @override
  void select(String id) {
    if (!isLegacyWorkModeId(id)) super.select(id);
  }
}
