import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_t_code_gui/src/domain/domain.dart';
import 'package:one_t_code_gui/src/l10n.dart';
import 'package:one_t_code_gui/src/ui/features/orchestrator/orchestrator_panel.dart';
import 'package:one_t_code_gui/src/ui/shared/shared.dart';
import 'package:one_t_code_gui/src/ui/theme/theme.dart';

const Map<String, String> _messages = {
  'gui.shared.retry': '重试',
  'gui.shared.error.unknown': '发生未知错误，请重试',
  'gui.todos.panel.title': '待办',
  'gui.todos.progress': '{done}/{total}',
  'gui.todos.progress.semantics': '已完成 {done} 项，共 {total} 项',
  'gui.todos.status.pending': '待处理',
  'gui.todos.status.in_progress': '进行中',
  'gui.todos.status.completed': '已完成',
  'gui.todos.empty.title': '暂无待办',
  'gui.todos.empty.body': '助手创建待办后会显示在这里',
  'gui.todos.loading': '正在加载待办…',
  'gui.todos.error.title': '无法加载待办',
};

void _bindTestTranslator() {
  bindTranslator((key, {Map<String, String>? vars}) {
    var text = _messages[key] ?? key;
    if (vars != null) {
      vars.forEach((k, v) => text = text.replaceAll('{$k}', v));
    }
    return text;
  });
}

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  Brightness brightness = Brightness.light,
  Size size = const Size(340, 800),
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final theme = brightness == Brightness.dark
      ? AppTheme.dark()
      : AppTheme.light();
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: textScaler,
            disableAnimations: disableAnimations,
          ),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pump();
}

int _cardCount(WidgetTester tester) {
  var count = 0;
  bool isCard(Decoration decoration) {
    if (decoration is! BoxDecoration) return false;
    if (decoration.boxShadow?.isNotEmpty ?? false) return true;
    final radius = decoration.borderRadius;
    if (radius is! BorderRadius) return false;
    final r = radius.topLeft.x;
    if (r < 8 || r >= 900) return false;
    final opaque = decoration.color != null && decoration.color!.a > 0;
    return opaque || decoration.border != null;
  }

  bool inButton(Element element) {
    var found = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is AppButton || ancestor.widget is AppIconButton) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  for (final element in find.byType(DecoratedBox).evaluate()) {
    if (inButton(element)) continue;
    if (isCard((element.widget as DecoratedBox).decoration)) count++;
  }
  return count;
}

const _todos = [
  TodoView(content: '写单元测试'),
  TodoView(content: '实现面板', activeForm: '正在实现面板', status: 'in_progress'),
  TodoView(content: '归档文档', status: 'completed'),
];

void main() {
  setUpAll(_bindTestTranslator);

  testWidgets('三态渲染：行式列表、图标、activeForm、进度条与卡片数 0', (tester) async {
    await _pump(tester, const TodosPanel(todos: _todos));
    expect(find.text('待办'), findsOneWidget);
    expect(find.text('1/3'), findsOneWidget);
    final progress = tester.widget<Text>(find.text('1/3'));
    expect(progress.style?.fontFamily, AppTokens.fontMono.first);
    expect(
      progress.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    final bar = tester.widget<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bar.value, closeTo(1 / 3, 0.001));
    expect(bar.backgroundColor, AppTokens.light.rowHover);
    expect(bar.color, AppTokens.light.primary);
    expect(bar.minHeight, 4);
    expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.text('写单元测试'), findsOneWidget);
    expect(find.text('正在实现面板'), findsOneWidget);
    expect(find.text('实现面板'), findsNothing);
    expect(find.text('归档文档'), findsOneWidget);
    final done = tester.widget<Text>(find.text('归档文档'));
    expect(done.style?.decoration, TextDecoration.lineThrough);
    expect(done.style?.color, AppTokens.light.textMuted);
    expect(done.style?.fontSize, 14);
    final active = tester.widget<Text>(find.text('正在实现面板'));
    expect(active.style?.fontWeight, AppTokens.light.weightSemibold);
    expect(active.style?.fontSize, 14);

    final dividers = tester
        .widgetList<Divider>(find.byType(Divider))
        .where((d) => d.color == AppTokens.light.divider);
    expect(dividers.length, 2);
    for (var i = 0; i < _todos.length; i++) {
      final height = tester
          .getSize(find.byKey(ValueKey('v3-todo-row-$i')))
          .height;
      expect(height, inInclusiveRange(32, 36));
    }
    expect(_cardCount(tester), 0);
    expect(find.byType(SurfaceCard), findsNothing);
  });

  testWidgets('进度语义为「已完成 N 项，共 M 项」', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const TodosPanel(todos: _todos));
    expect(find.bySemanticsLabel('已完成 1 项，共 3 项'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('进行中缺少 activeForm 时回退到 content', (tester) async {
    await _pump(
      tester,
      const TodosPanel(
        todos: [TodoView(content: '原内容', status: 'in_progress')],
      ),
    );
    expect(find.text('原内容'), findsOneWidget);
    expect(find.text('0/1'), findsOneWidget);
  });

  testWidgets('空态显示标题与说明，不显示进度，无卡片', (tester) async {
    await _pump(tester, const TodosPanel(todos: []));
    expect(find.text('待办'), findsOneWidget);
    expect(find.text('暂无待办'), findsOneWidget);
    expect(find.text('助手创建待办后会显示在这里'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.text('0/0'), findsNothing);
    expect(_cardCount(tester), 0);
  });

  testWidgets('加载态延迟显示骨架', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const TodosPanel(todos: _todos, loading: true));
    expect(find.bySemanticsLabel('正在加载待办…'), findsNothing);
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.bySemanticsLabel('正在加载待办…'), findsOneWidget);
    expect(_cardCount(tester), 0);
    handle.dispose();
  });

  testWidgets('错误态显示三要素与重试', (tester) async {
    var retried = 0;
    await _pump(
      tester,
      TodosPanel(
        todos: const [],
        error: 'gui.shared.error.unknown',
        onRetry: () => retried++,
      ),
    );
    expect(find.text('无法加载待办'), findsOneWidget);
    expect(find.text('发生未知错误，请重试'), findsOneWidget);
    expect(_cardCount(tester), 0);
    await tester.tap(find.text('重试'));
    expect(retried, 1);
  });

  testWidgets('减少动画时进行中显示静态图标', (tester) async {
    await _pump(
      tester,
      const TodosPanel(todos: _todos),
      disableAnimations: true,
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byIcon(Icons.timelapse), findsOneWidget);
  });

  testWidgets('语义：列表容器与每项状态标签', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const TodosPanel(todos: _todos));
    final labels = find.bySemanticsLabel(RegExp(r'^(待处理|进行中|已完成)(\n|$)'));
    expect(labels, findsNWidgets(3));
    final pending = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'^待处理(\n|$)')),
    );
    expect(pending.label, contains('写单元测试'));
    final completed = tester.getSemantics(
      find.bySemanticsLabel(RegExp(r'^已完成(\n|$)')),
    );
    expect(completed.label, contains('归档文档'));
    handle.dispose();
  });

  testWidgets('200% 文字缩放与亮暗主题下不溢出', (tester) async {
    const longTodos = [
      TodoView(
        content: '这是一条非常长的待办内容，用来验证在 200% 文字缩放下能够自动换行而不溢出，并且最多两行省略显示。',
        status: 'in_progress',
        activeForm: '正在处理一个特别长的进行中任务描述，用于检查换行与省略行为是否正确。',
      ),
      TodoView(content: '第二条待办', status: 'completed'),
    ];
    for (final brightness in Brightness.values) {
      await _pump(
        tester,
        const TodosPanel(todos: longTodos),
        brightness: brightness,
        size: const Size(300, 1000),
        textScaler: const TextScaler.linear(2.0),
        disableAnimations: true,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: brightness.name);
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets('文本对比度达标（${brightness.name}）', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        const TodosPanel(todos: _todos),
        brightness: brightness,
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });
  }
}
