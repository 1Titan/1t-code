import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _testMessages = {
  'gui.shared.retry': 'Retry',
  'gui.shared.cancel': 'Cancel',
  'gui.shared.close': 'Close',
  'gui.shared.copy': 'Copy',
  'gui.shared.copied': 'Copied',
  'gui.shared.loading': 'Loading…',
  'gui.shared.error.unknown': 'Something went wrong. Please try again.',
  'gui.chat.code.language': 'Text',
  'gui.chat.copyCode': 'Copy code',
  'gui.chat.copyTool': 'Copy tool details',
  'gui.chat.error.title': 'Something went wrong',
  'gui.chat.empty.title': 'Start a new conversation',
  'gui.chat.empty.body': 'Type a question to begin.',
  'gui.chat.tool.status.pending': 'Pending',
  'gui.chat.tool.status.running': 'Running',
  'gui.chat.tool.status.success': 'Done',
  'gui.chat.tool.status.error': 'Failed',
  'gui.chat.tool.status.denied': 'Denied',
  'gui.chat.tool.awaitingPermission': 'Awaiting permission',
  'gui.chat.tool.input': 'Input',
  'gui.chat.tool.output': 'Output',
  'gui.chat.tool.emptyOutput': 'No output',
  'gui.chat.tool.errorOutput': 'Error output',
  'gui.chat.tool.duration': 'Took {duration}',
  'gui.chat.tool.progress': 'Wrote {line}/{total} lines',
  'gui.chat.tool.newFile': 'New file',
  'gui.chat.tool.diff.added': 'Added',
  'gui.chat.tool.diff.removed': 'Removed',
  'gui.confirm.newSession.title': 'Discard current session and start new?',
  'gui.confirm.newSession.body': 'Unsaved content will not be kept.',
  'gui.confirm.newSession.action': 'Discard and start new',
  'gui.todos.empty.title': 'No to-dos yet',
  'gui.todos.empty.body': 'Tasks appear here.',
  'gui.shell.partialFailures.mcp': '{count} MCP servers not connected',
};

/// 绑定测试用短语翻译器，模拟真实本地化文案的短宽度。
void bindTestTranslator() {
  bindTranslator((key, {vars}) {
    var text = _testMessages[key] ?? key;
    if (vars != null) {
      vars.forEach((k, v) => text = text.replaceAll('{$k}', v));
    }
    return text;
  });
}

/// 用亮/暗主题与指定媒体查询包裹被测组件。
Widget wrapShared(
  Widget child, {
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
  TextScaler textScaler = TextScaler.noScaling,
  bool wrapScroll = true,
}) {
  final theme = brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.light();
  return MaterialApp(
    theme: theme,
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: disableAnimations,
          textScaler: textScaler,
          size: const Size(900, 700),
        ),
        child: Scaffold(
          body: Center(
            child: wrapScroll
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: child,
                  )
                : child,
          ),
        ),
      ),
    ),
  );
}

/// 提取所有 SelectableText 的纯文本内容。
List<String> selectableTexts(WidgetTester tester) {
  final result = <String>[];
  for (final element in find.byType(SelectableText).evaluate()) {
    final widget = element.widget as SelectableText;
    result.add(widget.textSpan?.toPlainText() ?? widget.data ?? '');
  }
  return result;
}
