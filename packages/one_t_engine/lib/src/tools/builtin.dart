import 'background.dart';
import 'file_tools.dart';
import 'misc_tools.dart';
import 'precise_edit.dart';
import 'shell_tool.dart';
import 'tool.dart';
import 'web_tools.dart';

/// 构造内置工具注册表。
ToolRegistry buildBuiltinRegistry({bool allowPrivateFetch = false, String? searchUrl, PreciseEditEngine? preciseEditEngine}) {
  final r = ToolRegistry();
  r.registerAll([
    ReadTool(),
    WriteTool(),
    EditTool(),
    MultiEditTool(),
    PreciseEditTool(engine: preciseEditEngine),
    NotebookEditTool(),
    GlobTool(),
    GrepTool(),
    BashTool(),
    BashOutputTool(),
    KillShellTool(),
    WebFetchTool(allowPrivate: allowPrivateFetch),
    WebSearchTool(searchUrlTemplate: searchUrl),
    TodoWriteTool(),
    TaskTool(),
    SkillTool(),
    AskUserQuestionTool(),
  ]);
  return r;
}
