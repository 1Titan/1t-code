/// Work Mode (工作模式 · PPT) public API.
///
/// Stable entry point for other layers:
/// - [PptService]: pure-Dart outline parsing (zip + XML) and PowerPoint COM
///   operations (render / create / edit) via the scripts in
///   `assets/workmode/`.
/// - [oneTEngineWorkTools]: `ppt` / `ppt_edit` tools for one_t_engine
///   (`List<BaseTool>`, register into `EngineOptions.tools`).
/// - [claudeSdkWorkTools]: the same tools as Claude Code SDK MCP tools
///   (`List<ClaudeSdkTool>`, register with `ClaudeSdkTools.register`).
library;

export 'live/ppt_work_bus.dart';
export 'live/ppt_work_controller.dart';
export 'ppt/ppt_models.dart';
export 'ppt/ppt_service.dart';
export 'ppt/ppt_tools.dart';
