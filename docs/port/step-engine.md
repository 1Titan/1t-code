# Step: restore legacy engine as `packages/one_t_engine`

Source: git tag `legacy/pre-baocode`. Restored verbatim: no logic edits; only
tests' imports changed (`package:one_t_code/one_t_code.dart` →
`package:one_t_engine/one_t_engine.dart`). Library sources keep relative imports.

## Extracted scope

- Dirs: `core`, `config`, `context`, `engine`, `providers`, `tools`,
  `permissions`, `sessions`, `sandbox`, `extensions`, `i18n`, `orchestrator`,
  `mcp`, `app/bootstrap.dart` (+ each dir's README.md).
- Excluded: `tui/`, `update/`, `acp/`, `headless/`, `app/onboarding.dart`
  (nothing extracted imports them).
- Size: 52 `.dart` sources + `lib/one_t_engine.dart` barrel = 53 files,
  ~11,200 lines, zero third-party dependencies (`dart:*` only).
- Barrel exports old public modules minus tui/update/acp/headless/onboarding,
  plus `providers/http_support.dart`, `tools/misc_tools.dart`,
  `tools/shell_tool.dart`; keeps the old `show` filters on `file_tools.dart`
  and `web_tools.dart`.
- `analysis_options.yaml` disables 6 style-only lints newer than the legacy code.

## Root wiring

Root `pubspec.yaml`: `packages/one_t_engine` in `workspace`; dependency
`one_t_engine: {path: packages/one_t_engine}`. Package pubspec: name
`one_t_engine`, `publish_to: none`, `resolution: workspace`, sdk `^3.13.4`, no
runtime deps, dev `test: ^1.25.0`.

## Tests

9 files in `packages/one_t_engine/test/` (`helpers.dart`, `fixtures/hook_block.dart`):
`core_test`, `engine_test`, `tools_test`, `sessions_test`, `context_test`,
`permissions_test`, `providers_test`. Tui-dependent tests and process-spawning
`mcp_test` were not copied.

Results (Dart 3.14.4): root `flutter pub get` OK; package `dart analyze` →
**No issues found**; `dart test` → **96 passed, 0 failed** (~2 s).

## Public API for the BaoCode AgentKernel adapter (all exported)

```dart
Future<AppBundle> bootstrap({required String cwd, Settings? settings,
  MockProvider? mock, String? resumeSessionId, String? sessionId,
  String? modelOverride, PermissionMode? modeOverride, int? maxTurnsOverride,
  bool loadMcp = true, void Function(String message)? onStatus,
  Future<String?> Function(String question, List<String>? options)? askUser,
  String? worktreesRootOverride});
// AppBundle { engine, settings, mcp, sandbox, skills, commands, store, outputStyles;
//   Future<void> dispose(); } — assembles settings, store, provider, tools,
//   permissions, MCP, skills/commands/hooks, returns Engine.
class EngineOptions { /* cwd, settings, provider, store, tools, permissions,
  sandbox?, hooks?, skills?, commands?, memoryFiles, askUser?, sleep, maxRetries,
  maxSubagentTurns, outputStyles?, worktreesRoot?, logger?, initialThinkingLevel,
  onTurnComplete?, initialRules */ }
class Engine {
  Engine(EngineOptions options);
  Stream<AgentEvent> get events;   // deltas, tool calls, permission asks…
  Future<void> start();  void cancel();  Future<void> dispose();
  Future<void> submit(String text, {List<ImageAttachment> images = const []});
  void answerPermission(bool allow, {bool always = false, String? id});
  Future<void> restoreFrom(List<AgentEvent> events);
  Future<void> setMode(PermissionMode mode);  Future<void> setModel(String model);
  Future<void> setThinkingLevel(ThinkingLevel level);
  Future<void> setOutputStyle(String? nameOrInline);  Future<void> compact();
  void setExtraSystemPrompt(String? prompt);
}
ModelProvider createProvider({required String type /* mock|anthropic|openai|
  openai-compatible */, String? baseUrl, String? apiKey, String? apiKeyEnv,
  String providerName = 'openai-compatible', MockProvider? mock,
  Map<String, ModelOverride> modelOverrides = const {}});
abstract class ModelProvider {
  String get name;  ProviderCapabilities capabilities(String model);
  Stream<ModelEvent> stream(ModelRequest request);
}
```

Adapter notes: transport-agnostic. Drive it with `submit()`, consume `events`,
answer permission prompts with `answerPermission(...)`, or build `EngineOptions`
directly when `bootstrap`'s file defaults don't fit BaoCode's kernel storage.
