import 'package:flutter/material.dart';

import 'kernel_types.dart';

/// The id of the Work mode option (工作模式) offered beside the programming
/// (`agent`) mode by the kernels.
const String kWorkModeId = 'work';

/// The id of the programming mode option (编程模式), the default of every
/// kernel that offers [kWorkModeId].
const String kAgentModeId = 'agent';

/// Whether [id] names the Work mode option.
bool isWorkModeOption(String? id) => id == kWorkModeId;

/// The Work mode option shared by the kernels that offer it: work on
/// slides and documents (PPT-first), editable like Agent.
const KernelOption kWorkModeOption = KernelOption(
  kWorkModeId,
  'Work',
  Icons.work_outline_rounded,
  'Work on slides and documents (PPT-first)',
);

/// The programming mode option for kernels whose mode axis is only
/// Agent/Work (e.g. 1t-code's own engine).
const KernelOption kAgentModeOption = KernelOption(
  kAgentModeId,
  'Agent',
  Icons.all_inclusive_rounded,
  'Program as usual',
);
