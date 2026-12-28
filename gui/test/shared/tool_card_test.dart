import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

import 'test_helpers.dart';

ToolItem _item({
  ToolStatus status = ToolStatus.success,
  String output = '',
  Map<String, dynamic> input = const {},
  ToolDiff? diff,
  int? progressLine,
  int? progressTotal,
  int durationMs = 0,
}) {
  return ToolItem(
    id: 'tool-1',
    name: 'Bash',
    summary: 'git status',
    status: status,
    input: input,
    output: output,
    diff: diff,
    progressLine: progressLine,
    progressTotal: progressTotal,
    durationMs: durationMs,
  );
}

void main() {
  setUpAll(bindTestTranslator);
  for (final status in ToolStatus.values) {
    testWidgets('ToolCard 渲染 ${status.name} 状态徽标与图标', (tester) async {
      await tester.pumpWidget(
        wrapShared(
          ToolCard(
            item: _item(status: status, output: 'done'),
          ),
        ),
      );
      final label = tr('gui.chat.tool.status.${status.name}');
      expect(
        find.descendant(of: find.byType(ToolCard), matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(ToolCard),
          matching: find.byType(StatusBadge),
        ),
        findsOneWidget,
      );
      // error / denied 自动展开输出；其他状态默认折叠。
      final expanded =
          status == ToolStatus.error || status == ToolStatus.denied;
      final outputTitle = status == ToolStatus.error
          ? tr('gui.chat.tool.errorOutput')
          : tr('gui.chat.tool.output');
      expect(find.text(outputTitle), expanded ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('点击头部展开/折叠并暴露 expanded 语义', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      wrapShared(ToolCard(item: _item(output: 'line-1'))),
    );
    final header = find.byType(FocusableAction);
    expect(header, findsOneWidget);
    expect(
      tester.getSemantics(header),
      isSemantics(hasExpandedState: true, isExpanded: false),
    );
    await tester.tap(header);
    await tester.pump();
    expect(find.text(tr('gui.chat.tool.output')), findsOneWidget);
    expect(find.text('line-1'), findsOneWidget);
    expect(
      tester.getSemantics(header),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    await tester.tap(header);
    await tester.pump();
    expect(find.text(tr('gui.chat.tool.output')), findsNothing);
    handle.dispose();
  });

  testWidgets('输入中的敏感键被打码，空输出显示无输出文案', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        ToolCard(
          item: _item(
            status: ToolStatus.error,
            input: const {'path': 'lib/a.dart', 'api_key': 'sk-secret-value'},
          ),
        ),
      ),
    );
    final texts = selectableTexts(tester);
    expect(texts.any((s) => s.contains('••••••')), isTrue);
    expect(texts.any((s) => s.contains('sk-secret-value')), isFalse);
    expect(texts.any((s) => s.contains('lib/a.dart')), isTrue);
    expect(find.text(tr('gui.chat.tool.emptyOutput')), findsOneWidget);
  });

  testWidgets('diff 高亮与写入进度、耗时渲染', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        ToolCard(
          item: _item(
            status: ToolStatus.running,
            durationMs: 1200,
            progressLine: 2,
            progressTotal: 5,
            diff: const ToolDiff(
              oldText: 'old line',
              newText: 'new line',
              isNewFile: true,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(FocusableAction));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(
      find.text(
        tr('gui.chat.tool.progress', vars: {'line': '2', 'total': '5'}),
      ),
      findsOneWidget,
    );
    expect(find.text(tr('gui.chat.tool.newFile')), findsOneWidget);
    expect(find.text('- old line'), findsOneWidget);
    expect(find.text('+ new line'), findsOneWidget);
    expect(
      find.text(tr('gui.chat.tool.duration', vars: {'duration': '1.2s'})),
      findsOneWidget,
    );
  });

  testWidgets('复制详情按钮调用 onCopy 回调', (tester) async {
    var copies = 0;
    await tester.pumpWidget(
      wrapShared(
        ToolCard(
          item: _item(output: 'ok'),
          onCopy: () => copies++,
        ),
      ),
    );
    expect(find.byTooltip(tr('gui.chat.copyTool')), findsOneWidget);
    await tester.tap(find.byTooltip(tr('gui.chat.copyTool')));
    await tester.pump();
    expect(copies, 1);
  });

  testWidgets('D-10 头部语义 label 只读一次且包含工具摘要与状态', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(wrapShared(ToolCard(item: _item(output: 'ok'))));
    final header = find.byType(FocusableAction);
    final node = tester.getSemantics(header);
    final status = tr('gui.chat.tool.status.success');
    expect(node, isSemantics(isButton: true, hasExpandedState: true));
    expect(node.label, 'Bash git status, $status');
    expect(node.label.split('Bash git status'), hasLength(2));
    // 复制按钮仍是独立可读的语义节点。
    expect(find.byTooltip(tr('gui.chat.copyTool')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('v3 行式：无卡片/阴影/浮起表面，错误状态带 2px danger 竖线', (tester) async {
    await tester.pumpWidget(
      wrapShared(
        ToolCard(
          item: _item(status: ToolStatus.error, output: 'boom'),
        ),
      ),
    );
    expect(find.byType(SurfaceCard), findsNothing);
    for (final element in tester.widgetList<Container>(
      find.byType(Container),
    )) {
      final decoration = element.decoration;
      if (decoration is BoxDecoration) {
        expect(decoration.boxShadow, isNull);
        expect(decoration.color, isNot(AppTokens.light.surfaceRaised));
      }
    }
    final header = find.byType(FocusableAction);
    expect(tester.getSize(header).height, lessThanOrEqualTo(44));

    final bar = find.byWidgetPredicate((w) {
      if (w is! DecoratedBox) return false;
      final decoration = w.decoration;
      if (decoration is! BoxDecoration) return false;
      final border = decoration.border;
      return border is Border &&
          border.left.width == 2 &&
          border.left.color == AppTokens.light.danger;
    });
    expect(bar, findsOneWidget);
  });

  testWidgets('成功状态默认折叠为单行，无外框容器', (tester) async {
    await tester.pumpWidget(wrapShared(ToolCard(item: _item(output: 'ok'))));
    expect(find.text(tr('gui.chat.tool.output')), findsNothing);
    expect(
      tester.getSize(find.byType(FocusableAction)).height,
      lessThanOrEqualTo(44),
    );
    expect(find.byIcon(Icons.terminal), findsOneWidget);
  });

  testWidgets('200% 文本缩放与减少动画不溢出', (tester) async {
    for (final status in ToolStatus.values) {
      await tester.pumpWidget(
        wrapShared(
          ToolCard(
            item: _item(
              status: status,
              input: const {'path': 'lib/a.dart'},
              output: 'ok',
              durationMs: 900,
              progressLine: 1,
              progressTotal: 2,
              diff: const ToolDiff(oldText: 'a', newText: 'b'),
            ),
          ),
          textScaler: const TextScaler.linear(2.0),
          disableAnimations: true,
        ),
      );
      if (status == ToolStatus.error || status == ToolStatus.denied) {
        await tester.pump();
      }
      expect(tester.takeException(), isNull, reason: status.name);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('ToolCard 对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        wrapShared(
          ToolCard(
            item: _item(
              status: ToolStatus.error,
              input: const {'path': 'lib/a.dart'},
              output: 'error happened',
              durationMs: 900,
              progressLine: 1,
              progressTotal: 2,
              diff: const ToolDiff(oldText: 'a', newText: 'b'),
            ),
          ),
          brightness: brightness,
        ),
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  }
}
