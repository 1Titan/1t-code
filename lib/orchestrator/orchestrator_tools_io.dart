import 'dart:async';
import 'dart:io';

import 'package:bao_remote/local.dart' show ClaudeEnvironment;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:path/path.dart' as p;

import '../platform/data_dir.dart' show writeFileAtomically;
import 'orchestrator_skill.dart';

bool _started = false;

/// Registers orchestrator MCP tools once on desktop outside `FLUTTER_TEST` and
/// installs/refreshes the built-in `1t-code-orchestrator` skill asynchronously.
void startOrchestratorTools(void Function() register) {
  if (_started || Platform.environment.containsKey('FLUTTER_TEST')) return;
  _started = true;
  unawaited(installOrchestratorSkill());
  register();
}

/// Writes `SKILL.md` for [OrchestratorSkill] into
/// `<configDir>/skills/1t-code-orchestrator/` when missing or managed & stale,
/// and removes the legacy `baocode-orchestrator` skill if it is managed.
Future<void> installOrchestratorSkill({String? configDir}) async {
  try {
    final root = configDir ?? await ClaudeEnvironment.configDir();
    await _removeLegacyManagedSkill(
      root,
      OrchestratorSkill.legacyName,
      OrchestratorSkill.isManaged,
    );
    final file = File(
      p.join(root, 'skills', OrchestratorSkill.name, 'SKILL.md'),
    );
    final existing = await file.exists() ? await file.readAsString() : null;
    final text = OrchestratorSkill.text();
    if (!OrchestratorSkill.stale(existing, text)) return;
    await file.parent.create(recursive: true);
    await writeFileAtomically(file, text);
  } on Object catch (error) {
    debugPrint('The orchestrator skill was not written: $error');
  }
}

Future<void> _removeLegacyManagedSkill(
  String root,
  String legacyName,
  bool Function(String?) isManaged,
) async {
  final dir = Directory(p.join(root, 'skills', legacyName));
  if (!await dir.exists()) return;
  final legacyFile = File(p.join(dir.path, 'SKILL.md'));
  if (!await legacyFile.exists()) return;
  final content = await legacyFile.readAsString();
  if (!isManaged(content)) return;
  await dir.delete(recursive: true);
}
